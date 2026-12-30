terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Partial configuration. Bucket, key and region are passed at init time with -backend-config,
  # so no account-specific state location is stored in this repository.
  backend "s3" {}
}
