# SAA/DVA: S3 -> Lambda -> DynamoDB con Terraform. Cada archivo subido al bucket queda anotado en la tabla.
# Ejecutar:  tflocal init && tflocal apply -auto-approve
# La 1.ª invocación tarda hasta ~1 min (arranque en frío de la Lambda en la VM).
# Probar:    echo hola > a.txt && aws s3 cp a.txt s3://subidas-lab/ && sleep 5 && aws dynamodb scan --table-name Subidas
# Borrar:    tflocal destroy -auto-approve
provider "aws" { region = "us-east-1" }

resource "aws_s3_bucket" "subidas" {
  bucket        = "subidas-lab"
  force_destroy = true # sin esto, "destroy" falla con BucketNotEmpty (igual que en AWS real)
}

resource "aws_dynamodb_table" "subidas" {
  name         = "Subidas"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "clave"
  attribute {
    name = "clave"
    type = "S"
  }
}

resource "aws_iam_role" "lambda" {
  name = "lambda-subidas"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "lambda.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

data "archive_file" "zip" {
  type        = "zip"
  source_file = "${path.module}/app.py"
  output_path = "${path.module}/app.zip"
}

resource "aws_lambda_function" "anotar" {
  function_name    = "anotar-subida"
  runtime          = "python3.12"
  handler          = "app.handler"
  role             = aws_iam_role.lambda.arn
  filename         = data.archive_file.zip.output_path
  source_code_hash = data.archive_file.zip.output_base64sha256
  environment {
    variables = { TABLA = aws_dynamodb_table.subidas.name }
  }
}

resource "aws_lambda_permission" "s3" {
  statement_id  = "s3-invoca"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.anotar.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.subidas.arn
}

resource "aws_s3_bucket_notification" "n" {
  bucket = aws_s3_bucket.subidas.id
  lambda_function {
    lambda_function_arn = aws_lambda_function.anotar.arn
    events              = ["s3:ObjectCreated:*"]
  }
  depends_on = [aws_lambda_permission.s3]
}
