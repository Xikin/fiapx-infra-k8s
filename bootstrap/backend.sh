#!/usr/bin/env bash
set -euo pipefail

REGION="${1:-${AWS_REGION:-us-east-1}}"

if ! ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text 2>/dev/null)"; then
  echo "ERRO: credenciais AWS ausentes ou expiradas." >&2
  echo "No Learner Lab, copie o bloco 'AWS CLI' de AWS Details para ~/.aws/credentials." >&2
  exit 1
fi

BUCKET="${2:-fiapx-tfstate-${ACCOUNT_ID}}"

echo "Conta:  ${ACCOUNT_ID}"
echo "Região: ${REGION}"
echo "Bucket: ${BUCKET}"

# --expected-bucket-owner: um bucket com este nome em outra conta (squatting) falha aqui
# e no create-bucket, em vez de passar a receber o state com os segredos.
OWNER=(--expected-bucket-owner "${ACCOUNT_ID}")

if aws s3api head-bucket --bucket "${BUCKET}" "${OWNER[@]}" 2>/dev/null; then
  echo "Bucket já existe nesta conta."
else
  if [ "${REGION}" = "us-east-1" ]; then
    aws s3api create-bucket --bucket "${BUCKET}" --region "${REGION}"
  else
    aws s3api create-bucket --bucket "${BUCKET}" --region "${REGION}" \
      --create-bucket-configuration "LocationConstraint=${REGION}"
  fi
  echo "Bucket criado."
fi

aws s3api put-bucket-versioning "${OWNER[@]}" \
  --bucket "${BUCKET}" \
  --versioning-configuration Status=Enabled

aws s3api put-bucket-encryption "${OWNER[@]}" \
  --bucket "${BUCKET}" \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

aws s3api put-public-access-block "${OWNER[@]}" \
  --bucket "${BUCKET}" \
  --public-access-block-configuration \
  "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

# O state leva senhas e chaves privadas: só TLS, como o bucket dos vídeos.
aws s3api put-bucket-policy "${OWNER[@]}" \
  --bucket "${BUCKET}" \
  --policy "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Sid\":\"SomenteTLS\",\"Effect\":\"Deny\",\"Principal\":\"*\",\"Action\":\"s3:*\",\"Resource\":[\"arn:aws:s3:::${BUCKET}\",\"arn:aws:s3:::${BUCKET}/*\"],\"Condition\":{\"Bool\":{\"aws:SecureTransport\":\"false\"}}}]}"

# Versões antigas do state (com segredos antigos) somem depois de 90 dias.
aws s3api put-bucket-lifecycle-configuration "${OWNER[@]}" \
  --bucket "${BUCKET}" \
  --lifecycle-configuration \
  '{"Rules":[{"ID":"expira-versoes-antigas","Status":"Enabled","Filter":{},"NoncurrentVersionExpiration":{"NoncurrentDays":90},"AbortIncompleteMultipartUpload":{"DaysAfterInitiation":1}}]}'

cat <<EOF

Pronto. Guarde o nome do bucket como secret TF_STATE_BUCKET em fiapx-infra-k8s, fiapx-infra-db e fiapx-auth-lambda.

Para inicializar localmente:

  terraform init \\
    -backend-config="bucket=${BUCKET}" \\
    -backend-config="region=${REGION}"
EOF
