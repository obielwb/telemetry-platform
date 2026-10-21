-- Incremental ETL watermarks, execution history, and bounded processing.
CREATE SCHEMA IF NOT EXISTS etl;


CREATE EXTENSION IF NOT EXISTS pgcrypto;


CREATE TABLE etl.watermark_bronze_silver (
  id             smallint    PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  lsn_processado bigint      NOT NULL DEFAULT 0,
  atualizado_em  timestamptz NOT NULL DEFAULT now(),
  execucao_id    uuid
);


INSERT INTO etl.watermark_bronze_silver (id, lsn_processado)
VALUES (1, 0)
ON CONFLICT (id) DO NOTHING;


CREATE TABLE etl.watermark_silver_gold (
  id                       smallint    PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  available_at_processado timestamptz NOT NULL,
  margem_seguranca        interval    NOT NULL DEFAULT interval '2 hours',
  atualizado_em            timestamptz NOT NULL DEFAULT now(),
  execucao_id              uuid
);


INSERT INTO etl.watermark_silver_gold (id, available_at_processado)
VALUES (1, timestamptz '2026-07-01 00:00:00+00')
ON CONFLICT (id) DO NOTHING;


CREATE TABLE etl.execucoes (
  execucao_id        uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  worker             text        NOT NULL
                      CHECK (worker IN ('bronze_silver', 'silver_gold')),
  iniciado_em        timestamptz NOT NULL DEFAULT now(),
  finalizado_em       timestamptz,
  status             text        NOT NULL DEFAULT 'em_execucao'
                      CHECK (status IN ('em_execucao', 'sem_pendencia', 'sucesso', 'falha')),
  linhas_processadas  integer,
  watermark_anterior  text,
  watermark_novo      text,
  erro               text
);


CREATE INDEX etl_execucoes_worker_status
    ON etl.execucoes (worker, status, iniciado_em DESC);


DROP FUNCTION silver.build_signal_point();

CREATE FUNCTION silver.build_signal_point(
  p_from_lsn bigint DEFAULT 0,
  p_to_lsn   bigint DEFAULT 9223372036854775807
) RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE n bigint;
BEGIN
  INSERT INTO silver.signal_point
    (ts, source, entity, metric, value, tags, available_at, _lsn)
  SELECT silver.ts_from_ms(b.ts),
         b.source, b.entity, b.metric, b.value,
         silver.jsonb_or_null(b.tags),
         silver.ts_from_ms(b.ts) + silver.latency_of(b.source),
         b._lsn
    FROM bronze.signal_point b
   WHERE b._lsn > p_from_lsn AND b._lsn <= p_to_lsn
  ON CONFLICT (ts, source, entity, metric) DO UPDATE
     SET value = EXCLUDED.value, tags = EXCLUDED.tags,
         available_at = EXCLUDED.available_at, _lsn = EXCLUDED._lsn
   WHERE silver.signal_point._lsn < EXCLUDED._lsn;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END
$$;


DROP FUNCTION silver.build_signal_bucket();

CREATE FUNCTION silver.build_signal_bucket(
  p_from_lsn bigint DEFAULT 0,
  p_to_lsn   bigint DEFAULT 9223372036854775807
) RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE n bigint;
BEGIN
  INSERT INTO silver.signal_bucket
    (bucket_ts, source, entity, metric, value, available_at, _lsn)
  SELECT silver.ts_from_ms(b.bts), b.source, b.entity, b.metric, b.value,
         silver.ts_from_ms(b.bts) + silver.latency_of(b.source),
         b._lsn
    FROM bronze.signal_bucket b
   WHERE b._lsn > p_from_lsn AND b._lsn <= p_to_lsn
  ON CONFLICT (bucket_ts, source, entity, metric) DO UPDATE
     SET value = EXCLUDED.value, available_at = EXCLUDED.available_at,
         _lsn = EXCLUDED._lsn
   WHERE silver.signal_bucket._lsn < EXCLUDED._lsn;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END
$$;

DROP FUNCTION silver.build_session_event();

CREATE FUNCTION silver.build_session_event(
  p_from_lsn bigint DEFAULT 0,
  p_to_lsn   bigint DEFAULT 9223372036854775807
) RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE n bigint;
BEGIN
  INSERT INTO silver.session_event (
    ts, event_id, event_name, session_id, device_id, user_id,
    app_bucket, app_env, app_target, app_version,
    device_manufacturer, device_model, device_os, route_path, duration,
    uf, isp, payload, available_at, _lsn)
  SELECT e.ts, e.event_id, e.event_name, e.session_id, e.device_id, e.user_id,
         e.app_bucket, e.app_env, e.app_target, e.app_version,
         e.device_manufacturer, e.device_model, e.device_os,
         e.route_path, e.duration,
         e.payload ->> 'uf',
         e.payload ->> 'isp',
         e.payload,
         e.ts,
         e._lsn
    FROM bronze.event e
   WHERE e._lsn > p_from_lsn AND e._lsn <= p_to_lsn
  ON CONFLICT (ts, event_id) DO UPDATE
     SET payload = EXCLUDED.payload, uf = EXCLUDED.uf, isp = EXCLUDED.isp,
         _lsn = EXCLUDED._lsn
   WHERE silver.session_event._lsn < EXCLUDED._lsn;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END
$$;


DROP FUNCTION gold.build_feature_bucket();

CREATE FUNCTION gold.build_feature_bucket(
  p_from timestamptz DEFAULT '-infinity',
  p_to   timestamptz DEFAULT 'infinity'
) RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE n bigint;
BEGIN
  INSERT INTO gold.feature_bucket (
    bucket_ts, source, entity, metric, value, hora_brt, dow, tem_jogo, available_at)
  SELECT s.bucket_ts, s.source, s.entity, s.metric, s.value,
         extract(hour FROM s.bucket_ts AT TIME ZONE 'America/Sao_Paulo')::smallint,
         extract(dow  FROM s.bucket_ts AT TIME ZONE 'America/Sao_Paulo')::smallint,
         EXISTS (
           SELECT 1 FROM gold.live_event_window w
            WHERE s.bucket_ts >= w.ts_start AND s.bucket_ts < w.ts_end
         ),
         s.available_at
    FROM silver.signal_bucket s
   WHERE s.available_at >= p_from AND s.available_at < p_to
  ON CONFLICT (bucket_ts, source, entity, metric) DO UPDATE
     SET value = EXCLUDED.value, tem_jogo = EXCLUDED.tem_jogo,
         available_at = EXCLUDED.available_at;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END
$$;


CREATE INDEX signal_bucket_disponivel ON silver.signal_bucket (available_at);


CREATE FUNCTION etl.proxima_faixa_lsn(p_from_lsn bigint, p_batch_size int)
RETURNS bigint
LANGUAGE sql STABLE AS $$
  SELECT max(lsn) FROM (
    SELECT lsn FROM bronze.change_log
     WHERE lsn > p_from_lsn
     ORDER BY lsn
     LIMIT p_batch_size
  ) faixa;
$$;


CREATE FUNCTION etl.executar_bronze_silver(p_batch_size int DEFAULT 5000)
RETURNS TABLE (status text, linhas bigint, de_lsn bigint, ate_lsn bigint, erro text)
LANGUAGE plpgsql AS $$
DECLARE
  v_from bigint;
  v_to   bigint;
  v_n    bigint;
  v_erro text;
BEGIN
  SELECT lsn_processado INTO v_from
    FROM etl.watermark_bronze_silver WHERE id = 1 FOR UPDATE;

  v_to := etl.proxima_faixa_lsn(v_from, p_batch_size);

  IF v_to IS NULL THEN
    RETURN QUERY SELECT 'sem_pendencia'::text, 0::bigint, v_from, v_from, NULL::text;
    RETURN;
  END IF;

  BEGIN
    v_n := silver.build_signal_point(v_from, v_to)
         + silver.build_signal_bucket(v_from, v_to)
         + silver.build_session_event(v_from, v_to);
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_erro = MESSAGE_TEXT;
    INSERT INTO etl.execucoes
      (worker, status, finalizado_em, watermark_anterior, erro)
    VALUES ('bronze_silver', 'falha', now(), v_from::text, v_erro);
    RETURN QUERY SELECT 'falha'::text, 0::bigint, v_from, v_to, v_erro;
    RETURN;
  END;

  INSERT INTO etl.execucoes
    (worker, status, finalizado_em, linhas_processadas,
     watermark_anterior, watermark_novo)
  VALUES ('bronze_silver', 'sucesso', now(), v_n, v_from::text, v_to::text);

  UPDATE etl.watermark_bronze_silver
     SET lsn_processado = v_to, atualizado_em = now()
   WHERE id = 1;

  RETURN QUERY SELECT 'sucesso'::text, v_n, v_from, v_to, NULL::text;
END
$$;


CREATE FUNCTION etl.executar_silver_gold(p_janela_max_segundos int DEFAULT 14400)
RETURNS TABLE (status text, linhas bigint, de_ts timestamptz, ate_ts timestamptz, erro text)
LANGUAGE plpgsql AS $$
DECLARE
  v_processado timestamptz;
  v_margem     interval;
  v_from       timestamptz;
  v_to         timestamptz;
  v_n          bigint;
  v_erro       text;
BEGIN
  SELECT available_at_processado, margem_seguranca
    INTO v_processado, v_margem
    FROM etl.watermark_silver_gold WHERE id = 1 FOR UPDATE;

  IF p_janela_max_segundos <= extract(epoch FROM v_margem) THEN
    RAISE EXCEPTION
      'etl.executar_silver_gold: p_janela_max_segundos (% s) precisa ser MAIOR '
      'que margem_seguranca (%, = % s), senao o watermark nao avanca',
      p_janela_max_segundos, v_margem, extract(epoch FROM v_margem);
  END IF;

  v_from := v_processado - v_margem;
  v_to   := LEAST(sim.now(), v_processado + make_interval(secs => p_janela_max_segundos));

  IF v_to <= v_from THEN
    RETURN QUERY SELECT 'sem_pendencia'::text, 0::bigint, v_from, v_from, NULL::text;
    RETURN;
  END IF;

  BEGIN
    v_n := gold.build_live_event_window()
         + gold.build_incident_window()
         + gold.build_feature_bucket(v_from, v_to);
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_erro = MESSAGE_TEXT;
    INSERT INTO etl.execucoes
      (worker, status, finalizado_em, watermark_anterior, erro)
    VALUES ('silver_gold', 'falha', now(), v_processado::text, v_erro);
    RETURN QUERY SELECT 'falha'::text, 0::bigint, v_from, v_to, v_erro;
    RETURN;
  END;

  INSERT INTO etl.execucoes
    (worker, status, finalizado_em, linhas_processadas,
     watermark_anterior, watermark_novo)
  VALUES ('silver_gold', 'sucesso', now(), v_n,
          v_processado::text, (v_to - v_margem)::text);

  UPDATE etl.watermark_silver_gold
     SET available_at_processado = v_to - v_margem, atualizado_em = now()
   WHERE id = 1;

  RETURN QUERY SELECT 'sucesso'::text, v_n, v_from, v_to, NULL::text;
END
$$;

