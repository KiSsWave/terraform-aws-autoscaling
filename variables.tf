variable "aws_region" {
  type        = string
  description = "AWS Region"
}

variable "vpc_name" {
  type = string
}

variable "app_name" {
  type = string
}

variable "app_port" {
  type = number
}
