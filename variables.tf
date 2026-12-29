variable "region" {
  description = "AWS Region"
  type        = string
  default     = "us-east-1"
}

variable "vpc_id" {
  description = "ID de la VPC"
  type        = string
  default     = "vpc-01824e998b028ae5a"
}

variable "subnets" {
  description = "Subredes en distintas zonas de disponibilidad (us-east-1a, us-east-1b, us-east-1c)"
  type        = list(string)
  default = [
    "subnet-0d5a5952772c3d74b",
    "subnet-06e046a4210a14f42",
    "subnet-0c1a2c04b0c962267"
  ]
}

variable "ami_id" {
  description = "Id de la AMI (Amazon Linux 2023 x86_64)"
  type        = string
  default     = "ami-03bb220679d2049ac"
}

variable "tipo_instancia" {
  description = "Tipo de Instancia EC2"
  type        = string
  default     = "t3.micro"
}

variable "nombre_llave" {
  description = "Nombre del par de llaves"
  type        = string
  default     = "vockey"
}

variable "cantidad_instancias" {
  description = "Cantidad de instancias EC2"
  type        = number
  default     = 3
}

variable "puerto_api" {
  description = "Puerto de la API RESTful en EC2"
  type        = number
  default     = 8080
}

variable "ip_autorizada_ssh" {
  description = "IP publica autorizada para acceso SSH restringido (/32)"
  type        = string
  default     = "190.57.188.111/32"
}

variable "db_nombre" {
  description = "Nombre de la base de datos en RDS PostgreSQL"
  type        = string
  default     = "productosdb"
}

variable "db_usuario" {
  description = "Usuario administrador de RDS PostgreSQL"
  type        = string
  default     = "dbadmin"
}

variable "db_password" {
  description = "Contrasena de RDS PostgreSQL"
  type        = string
  sensitive   = true
  default     = "UceGridCloud2026"
}

variable "repo_api_url" {
  description = "URL del repositorio GitHub con el codigo fuente de la API Quarkus"
  type        = string
  default     = "https://github.com/KevinPozo/api-productos-quarkus-kp.git"
}
