#  provider "google" {
#   project     = "organic-storm-476711-i1"
#   credentials = file("E:/stdymtrls/stdygcpkey/compute-terraform.json")
#   region      = "asia-south1"
# }
# terraform {
#   required_providers {
#     google = {
#       source  = "hashicorp/google"
#       version = "~> 7.10"
#     }
#   }

#   required_version = ">= 1.3.0"
# }
# # resource "google_bigquery_dataset" "testbigquery" {
# #   dataset_id                  = "sush_data"
# #   description                 = "for rnd"
# #   location                    = "asia-south1"
# #   project                     = "organic-storm-476711-i1"
# #   deletion_protection  = false  

# # }

# # resource "google_bigquery_table" "default" {
# #   dataset_id = google_bigquery_dataset.testbigquery.dataset_id
# #   table_id   = "blpdata"
# #   project =  "organic-storm-476711-i1"

# #   time_partitioning {
# #     type = "DAY"
# #   }

# #   schema = <<EOF
# # [
# #   {
# #     "name": "permalink",
# #     "type": "STRING",
# #     "mode": "NULLABLE",
# #     "description": "The Permalink"
# #   },
# #   {
# #     "name": "state",
# #     "type": "STRING",
# #     "mode": "NULLABLE",
# #     "description": "State where the head office is located"
# #   }
# # ]
# # EOF
# # }