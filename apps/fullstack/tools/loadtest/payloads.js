/** Independently generated load-test changes for the public source contracts. */

// Illustrative source families; no production traffic distribution is implied.
export const FONTES = ['prometheus', 'rpaas', 'npaw'];

const ESTADOS = ['SP', 'RJ', 'MG', 'RS', 'BA', 'PR'];
const ISPS = ['vivo', 'claro', 'tim', 'oi'];

// The workload deliberately favors metric series to exercise repeated-key merges.
const TABELAS_PESADAS = ['signal_point', 'signal_bucket'];
const TABELAS_LEVES = ['device_hourly', 'geo_hourly', 'player_hourly', 'incidents'];

export function tabelaAleatoria() {
  // An arbitrary 80/20 mix creates contention while still covering multiple tables.
  if (Math.random() < 0.8) {
    return TABELAS_PESADAS[Math.floor(Math.random() * TABELAS_PESADAS.length)];
  }
  return TABELAS_LEVES[Math.floor(Math.random() * TABELAS_LEVES.length)];
}

let contadorEntidade = 0;
let contadorHorario = 0;
let contadorIncidente = 0;

function aleatorioDe(lista) {
  return lista[Math.floor(Math.random() * lista.length)];
}

function bucketDeMinuto(agora) {
  return agora - (agora % 60000);
}

function bucketDeHora(agora) {
  return agora - (agora % 3600000);
}

// Each constructor must match the minimal public schema.
const CONSTRUTORES_POR_TABELA = {
  signal_point(agora) {
    return {
      pk: {
        ts: bucketDeMinuto(agora),
        source: aleatorioDe(FONTES),
        entity: `k6-entity-${contadorEntidade++ % 5000}`,
        metric: 'latency_ms',
      },
      after: { value: Math.random() * 500 },
    };
  },
  signal_bucket(agora) {
    return {
      pk: {
        bts: bucketDeMinuto(agora),
        source: aleatorioDe(FONTES),
        entity: `k6-entity-${contadorEntidade++ % 5000}`,
        metric: 'latency_ms',
      },
      after: { value: Math.random() * 500 },
    };
  },
  device_hourly(agora) {
    return {
      pk: {
        hour_ts: bucketDeHora(agora),
        device: `k6-device-${contadorHorario++ % 200}`,
      },
      after: {
        sessions: Math.floor(Math.random() * 1000),
        errors: Math.floor(Math.random() * 50),
      },
    };
  },
  geo_hourly(agora) {
    return {
      pk: {
        hour_ts: bucketDeHora(agora),
        state_province: aleatorioDe(ESTADOS),
        isp: aleatorioDe(ISPS),
      },
      after: {
        sessions: Math.floor(Math.random() * 1000),
        errors: Math.floor(Math.random() * 50),
      },
    };
  },
  player_hourly(agora) {
    return {
      pk: {
        hour_ts: bucketDeHora(agora),
        player: `k6-player-${contadorHorario++ % 20}`,
      },
      after: {
        sessions: Math.floor(Math.random() * 1000),
        errors: Math.floor(Math.random() * 50),
      },
    };
  },
  incidents(agora) {
    // Include the timestamp so the synthetic incident satisfies the source contract.
    return {
      pk: { sys_id: `k6-inc-${contadorIncidente++ % 1000}` },
      after: {
        opened_at: agora,
        short_description: 'Synthetic load-test incident',
        external_impact: 'yes',
      },
    };
  },
};

/** Build an independently generated change envelope. */
export function changeEventAleatorio() {
  const agora = Date.now();
  const tabela = tabelaAleatoria();
  const { pk, after } = CONSTRUTORES_POR_TABELA[tabela](agora);

  return {
    source_table: tabela,
    op: 'u',
    pk,
    after,
    captured_at: new Date(agora).toISOString(),
  };
}

export function loteAleatorio(n) {
  const changes = [];
  for (let i = 0; i < n; i++) {
    changes.push(changeEventAleatorio());
  }
  return changes;
}
