# Reference storage for externally supplied bulk-loader inputs.
# Versioning preserves prior input versions after accidental overwrites or deletes.
#
# O bucket em si nasce FORA do Terraform (aws s3api create-bucket), pelo
# mesmo motivo de flow_logs/alb_logs (ver locals.tf): a SCP do Academy nega a
# releitura que o recurso `aws_s3_bucket` faz logo depois de criar ou
# importar, e nesta versao do provider isso derruba o Terraform com panic em
# vez de so falhar. `local.origem_bucket_name` mantem o nome deterministico.

resource "aws_s3_bucket_versioning" "origem" {
  bucket = local.origem_bucket_name

  versioning_configuration {
    status = "Enabled"
  }
}

# Bulk input objects are private and are not website assets.
resource "aws_s3_bucket_public_access_block" "origem" {
  bucket = local.origem_bucket_name

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "origem" {
  bucket = local.origem_bucket_name

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Expire noncurrent versions to bound retained input storage.
resource "aws_s3_bucket_lifecycle_configuration" "origem" {
  bucket = local.origem_bucket_name

  rule {
    id     = "expira-versao-antiga"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }

  depends_on = [aws_s3_bucket_versioning.origem]
}
