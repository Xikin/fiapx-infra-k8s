# Senhas do RabbitMQ e do Redis do cluster. O deploy cria os Secrets do
# Kubernetes a partir destes parâmetros; as aplicações leem só as URLs.
resource "random_password" "rabbitmq" {
  length  = 32
  special = false # entra na URL
}

resource "random_password" "rabbitmq_cookie" {
  length  = 48
  special = false
}

resource "random_password" "redis" {
  length  = 32
  special = false # entra na URL
}

locals {
  rabbitmq_usuario = "fiapx"
  segredos = {
    "plataforma/rabbitmq_password" = random_password.rabbitmq.result
    "plataforma/rabbitmq_cookie"   = random_password.rabbitmq_cookie.result
    "plataforma/redis_password"    = random_password.redis.result
    "plataforma/tls_key"           = tls_private_key.servidor.private_key_pem
    "mensageria/rabbitmq_url"      = "amqps://${local.rabbitmq_usuario}:${random_password.rabbitmq.result}@rabbitmq.plataforma.svc.cluster.local:5671"
    "cache/redis_url"              = "rediss://:${random_password.redis.result}@redis.plataforma.svc.cluster.local:6379"
  }
}
