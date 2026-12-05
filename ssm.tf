# Contrato com os outros repositórios: ninguém lê o state deste.
locals {
  parametros = {
    "network/vpc_id"                 = aws_vpc.this.id
    "network/public_subnet_ids"      = join(",", [for s in aws_subnet.public : s.id])
    "network/private_subnet_ids"     = join(",", [for s in aws_subnet.private : s.id])
    "eks/cluster_name"               = aws_eks_cluster.this.name
    "eks/node_security_group_id"     = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
    "ecr/video_api_repository"       = aws_ecr_repository.this["video-api"].repository_url
    "ecr/video_processor_repository" = aws_ecr_repository.this["video-processor"].repository_url
    "s3/bucket"                      = aws_s3_bucket.videos.id
    "plataforma/tls_ca_crt"          = tls_self_signed_cert.ca.cert_pem
    "plataforma/tls_crt"             = tls_locally_signed_cert.servidor.cert_pem
  }
}

resource "aws_ssm_parameter" "publico" {
  #checkov:skip=CKV2_AWS_34:Identificadores públicos, não segredos; a fiapx-auth-lambda lê o endpoint com insecure_value, que só vale para String.
  for_each = local.parametros

  name  = "${local.ssm_prefix}/${each.key}"
  type  = "String"
  value = each.value
}

resource "aws_ssm_parameter" "segredo" {
  #checkov:skip=CKV_AWS_337:Chave gerenciada aws/ssm; CMK fora do alcance da LabRole.
  for_each = nonsensitive(toset(keys(local.segredos)))

  name  = "${local.ssm_prefix}/${each.key}"
  type  = "SecureString"
  value = local.segredos[each.key]
}

# Endereço do Load Balancer da Video API: nasce com um valor provisório e é
# sobrescrito pelo deploy da API; o gateway da fiapx-auth-lambda lê daqui.
resource "aws_ssm_parameter" "video_api_endpoint" {
  #checkov:skip=CKV2_AWS_34:Identificadores públicos, não segredos; a fiapx-auth-lambda lê o endpoint com insecure_value, que só vale para String.
  name  = "${local.ssm_prefix}/video-api/endpoint"
  type  = "String"
  value = "pendente-primeiro-deploy.invalid"

  lifecycle {
    ignore_changes = [value]
  }
}
