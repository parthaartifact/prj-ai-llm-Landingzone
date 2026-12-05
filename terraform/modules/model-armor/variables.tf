variable "project_id" {
  type = string
}

variable "location" {
  description = "Model Armor location. Must be a region where Model Armor is available (check GCP docs)."
  type        = string
}

variable "template_id" {
  type = string
}

variable "prompt_injection_confidence" {
  description = "LOW_AND_ABOVE (strictest), MEDIUM_AND_ABOVE or HIGH."
  type        = string
  default     = "MEDIUM_AND_ABOVE"
}

variable "rai_filters" {
  description = "Responsible-AI filter type => confidence level."
  type        = map(string)
  default = {
    HATE_SPEECH       = "MEDIUM_AND_ABOVE"
    HARASSMENT        = "MEDIUM_AND_ABOVE"
    SEXUALLY_EXPLICIT = "MEDIUM_AND_ABOVE"
    DANGEROUS         = "MEDIUM_AND_ABOVE"
  }
}
