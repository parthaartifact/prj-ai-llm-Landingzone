terraform {
  backend "gcs" {
    # bucket is passed at init time:  terraform init -backend-config="bucket=<STATE_BUCKET>"
    prefix = "llm-landing-zone/prod"
  }
}
