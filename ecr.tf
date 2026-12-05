# Mesma conta: os nós puxam as imagens com a LabRole, sem imagePullSecret.
resource "aws_ecr_repository" "this" {
  #checkov:skip=CKV_AWS_51:Tags mutáveis de propósito: o deploy publica também a tag latest.
  #checkov:skip=CKV_AWS_136:AES256 gerenciado pela AWS; CMK fora do alcance da LabRole.
  for_each = toset(["video-api", "video-processor"])

  name                 = "${local.name}-${each.key}"
  image_tag_mutability = "MUTABLE"
  force_delete         = true # no lab o destroy é rotina

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "this" {
  for_each   = aws_ecr_repository.this
  repository = each.value.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Mantem as 15 imagens mais recentes"
      selection    = { tagStatus = "any", countType = "imageCountMoreThan", countNumber = 15 }
      action       = { type = "expire" }
    }]
  })
}
