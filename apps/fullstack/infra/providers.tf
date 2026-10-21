provider "aws" {
  region = var.region

  # Consistent tags keep resource ownership and cost allocation inspectable.
  default_tags {
    tags = {
      Project     = "argus"
      Component   = "telemetry-ingestion"
      Environment = var.environment
      ManagedBy   = "terraform"
      Repo        = "obielwb/telemetry-platform"
    }
  }
}
