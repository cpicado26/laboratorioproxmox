import os
import boto3

# Dentro de LocalStack, AWS_ENDPOINT_URL ya apunta al simulador.
tabla = boto3.resource("dynamodb").Table(os.environ["TABLA"])

def handler(event, context):
    for r in event["Records"]:
        tabla.put_item(Item={"clave": r["s3"]["object"]["key"], "bucket": r["s3"]["bucket"]["name"], "tamano": r["s3"]["object"].get("size", 0)})
    return {"anotados": len(event["Records"])}
