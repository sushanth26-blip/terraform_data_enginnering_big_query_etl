terraform {
  required_version = ">= 1.3.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }
}

# ------------------------------
# VARIABLES
# ------------------------------
variable "project_id" {
  description = "GCP Project ID"
  type        = string
  default     = "organic-storm-476711-i1"
}

variable "region" {
  description = "GCP region for deployment"
  type        = string
  default     = "asia-south1"
}

variable "function_name" {
  description = "Cloud Function name"
  type        = string
  default     = "python-function-demo"
}

variable "use_inline_source" {
  description = "Use inline source code (true) or external directory (false)"
  type        = bool
  default     = true
}

variable "source_dir" {
  description = "Path to function source code directory (used when use_inline_source=false)"
  type        = string
  default     = "function-source"
}

# ------------------------------
# LOCALS
# ------------------------------
locals {
  resolved_source_dir = "${path.module}/${var.source_dir}"
}

# ------------------------------
# PROVIDER
# ------------------------------
provider "google" {
  project = var.project_id
  region  = var.region
}

# ------------------------------
# ENABLE REQUIRED APIS
# ------------------------------
resource "google_project_service" "cloudfunctions" {
  project = var.project_id
  service = "cloudfunctions.googleapis.com"
}

resource "google_project_service" "cloudbuild" {
  project = var.project_id
  service = "cloudbuild.googleapis.com"
}

resource "google_project_service" "artifactregistry" {
  project = var.project_id
  service = "artifactregistry.googleapis.com"
}

# ------------------------------
# STORAGE BUCKET
# ------------------------------
resource "google_storage_bucket" "function_bucket" {
  name                        = "${var.project_id}-cf-bucket-${random_id.suffix.hex}"
  location                    = var.region
  uniform_bucket_level_access = true
}

resource "random_id" "suffix" {
  byte_length = 3
}

# ------------------------------
# INLINE FUNCTION SOURCE (Python)
# ------------------------------
data "archive_file" "function_source_inline" {
  count       = var.use_inline_source ? 1 : 0
  type        = "zip"
  output_path = "${path.module}/function-source.zip"

  source {
    filename = "main.py"
    content  = <<EOF
import functions_framework
import json

@functions_framework.http
def hello_world(request):
    request_json = request.get_json(silent=True)
    name = None
    if request_json and 'name' in request_json:
        name = request_json['name']
    else:
        name = 'World'
    return json.dumps({'message': f'Hello {name}!'})
EOF
  }

  source {
    filename = "requirements.txt"
    content  = <<EOF
functions-framework==3.5.0
EOF
  }
}

# ------------------------------
# EXTERNAL SOURCE OPTION
# ------------------------------
data "archive_file" "function_source_dir" {
  count       = var.use_inline_source ? 0 : 1
  type        = "zip"
  output_path = "${path.module}/function-source.zip"
  source_dir  = local.resolved_source_dir
}

# ------------------------------
# SOURCE SELECTION
# ------------------------------
locals {
  function_source_output_path = var.use_inline_source ? data.archive_file.function_source_inline[0].output_path : data.archive_file.function_source_dir[0].output_path
  function_source_output_md5  = var.use_inline_source ? data.archive_file.function_source_inline[0].output_md5  : data.archive_file.function_source_dir[0].output_md5
}

# ------------------------------
# UPLOAD FUNCTION ZIP TO GCS
# ------------------------------
resource "google_storage_bucket_object" "function_source" {
  name   = "function-source-${local.function_source_output_md5}.zip"
  bucket = google_storage_bucket.function_bucket.name
  source = local.function_source_output_path
}

# ------------------------------
# SERVICE ACCOUNT
# ------------------------------
resource "google_service_account" "function_sa" {
  account_id   = "${var.function_name}-sa"
  display_name = "Service Account for Cloud Function"
}

# ------------------------------
# CLOUD FUNCTION (GEN 2)
# ------------------------------
resource "google_cloudfunctions2_function" "function" {
  name        = var.function_name
  location    = var.region
  description = "Terraform deployed Cloud Function (Python)"

  build_config {
    runtime     = "python311"
    entry_point = "hello_world"

    source {
      storage_source {
        bucket = google_storage_bucket.function_bucket.name
        object = google_storage_bucket_object.function_source.name
      }
    }
  }

  service_config {
    available_memory = "256M"
    timeout_seconds  = 60
    max_instance_count = 3
    min_instance_count = 0
    service_account_email = google_service_account.function_sa.email
    ingress_settings = "ALLOW_ALL"
    all_traffic_on_latest_revision = true
  }

  depends_on = [
    google_project_service.cloudfunctions,
    google_project_service.cloudbuild,
    google_project_service.artifactregistry
  ]
}

# ------------------------------
# IAM PERMISSION (PUBLIC INVOKER)
# ------------------------------
resource "google_cloudfunctions2_function_iam_member" "invoker" {
  project        = google_cloudfunctions2_function.function.project
  location       = google_cloudfunctions2_function.function.location
  cloud_function = google_cloudfunctions2_function.function.name
  role           = "roles/cloudfunctions.invoker"
  member         = "allUsers"
}

# ------------------------------
# OUTPUTS
# ------------------------------
output "function_name" {
  value       = google_cloudfunctions2_function.function.name
  description = "Deployed Cloud Function Name"
}

output "function_url" {
  value       = google_cloudfunctions2_function.function.service_config[0].uri
  description = "Public URL of the deployed Cloud Function"
}
