# Vídeos enviados (videos/) e zips de frames (zips/), lidos pela API e pelo worker
# com a LabRole dos nós.
resource "aws_s3_bucket" "videos" {
  #checkov:skip=CKV_AWS_18:Log de acesso exigiria um segundo bucket; os eventos da API já registram cada envio.
  #checkov:skip=CKV_AWS_144:Replicação entre regiões fora do escopo do lab.
  #checkov:skip=CKV_AWS_145:SSE-S3 (AES256); CMK fora do alcance da LabRole.
  #checkov:skip=CKV2_AWS_62:O worker é avisado pela fila do RabbitMQ, não por evento do S3.
  #checkov:skip=CKV_AWS_21:Sem versionamento: cada vídeo e cada zip é gravado uma vez, numa chave própria.
  bucket        = "${local.name}-videos-${data.aws_caller_identity.current.account_id}"
  force_destroy = true # no lab o destroy é rotina
}

resource "aws_s3_bucket_public_access_block" "videos" {
  bucket                  = aws_s3_bucket.videos.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "videos" {
  bucket = aws_s3_bucket.videos.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "videos" {
  bucket = aws_s3_bucket.videos.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Upload que o navegador abandonou não fica cobrando storage.
resource "aws_s3_bucket_lifecycle_configuration" "videos" {
  bucket = aws_s3_bucket.videos.id
  rule {
    id     = "abortar-uploads-incompletos"
    status = "Enabled"
    filter {}
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}

# Recusa qualquer acesso sem TLS, inclusive pelas URLs assinadas.
resource "aws_s3_bucket_policy" "videos" {
  bucket = aws_s3_bucket.videos.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "SomenteTLS"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [aws_s3_bucket.videos.arn, "${aws_s3_bucket.videos.arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })

  depends_on = [aws_s3_bucket_public_access_block.videos]
}
