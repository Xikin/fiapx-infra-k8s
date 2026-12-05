variable "region" {
  description = "Região AWS; o Learner Lab libera us-east-1"
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Prefixo do nome de todos os recursos"
  type        = string
  default     = "fiapx"
}

variable "environment" {
  description = "Ambiente lógico (homolog ou prod)"
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["homolog", "prod"], var.environment)
    error_message = "environment deve ser 'homolog' ou 'prod'."
  }
}

variable "vpc_cidr" {
  description = "CIDR da VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "azs" {
  description = "Zonas de disponibilidade; o EKS exige pelo menos duas"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]

  validation {
    condition     = length(var.azs) >= 2
    error_message = "O EKS exige no mínimo duas zonas de disponibilidade."
  }
}

variable "kubernetes_version" {
  description = "Versão do Kubernetes do EKS; fora do suporte padrão a AWS cobra suporte estendido"
  type        = string
  default     = "1.34"
}

variable "lab_role_name" {
  description = "Role existente usada pelo cluster e pelos nós (o Learner Lab não deixa criar roles)"
  type        = string
  default     = "LabRole"
}

variable "node_instance_types" {
  description = "Tipos de instância dos nós; o ffmpeg do worker pede t3.medium (2 vCPU, 4 GiB)"
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_min_size" {
  description = "Mínimo de nós"
  type        = number
  default     = 2
}

variable "node_max_size" {
  description = "Máximo de nós; é o teto real do HPA dos workers"
  type        = number
  default     = 4

  validation {
    condition     = var.node_max_size >= var.node_min_size
    error_message = "node_max_size deve ser maior ou igual a node_min_size."
  }
}
