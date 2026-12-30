provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "enterprise-agentic-ai"
      Chapter     = "29"
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}
