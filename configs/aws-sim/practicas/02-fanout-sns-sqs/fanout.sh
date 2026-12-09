#!/bin/bash
# SAA/DVA: patrón fan-out. Un tema SNS reparte cada mensaje a 2 colas SQS; la cola "pedidos" tiene DLQ.
set -e
T=$(aws sns create-topic --name eventos --query TopicArn --output text)
DLQ=$(aws sqs create-queue --queue-name pedidos-dlq --query QueueUrl --output text)
DLQ_ARN=$(aws sqs get-queue-attributes --queue-url $DLQ --attribute-names QueueArn --query Attributes.QueueArn --output text)
Q1=$(aws sqs create-queue --queue-name pedidos --attributes "{\"RedrivePolicy\":\"{\\\"deadLetterTargetArn\\\":\\\"$DLQ_ARN\\\",\\\"maxReceiveCount\\\":\\\"3\\\"}\"}" --query QueueUrl --output text)
Q2=$(aws sqs create-queue --queue-name auditoria --query QueueUrl --output text)
for Q in $Q1 $Q2; do
  ARN=$(aws sqs get-queue-attributes --queue-url $Q --attribute-names QueueArn --query Attributes.QueueArn --output text)
  aws sns subscribe --topic-arn $T --protocol sqs --notification-endpoint $ARN >/dev/null
done
aws sns publish --topic-arn $T --message "pedido 42 creado" >/dev/null
echo "pedidos:";   aws sqs receive-message --queue-url $Q1 --query "Messages[0].Body" --output text | jq -r .Message
echo "auditoria:"; aws sqs receive-message --queue-url $Q2 --query "Messages[0].Body" --output text | jq -r .Message
# Ejercicio: lee 4 veces el mismo mensaje de "pedidos" sin borrarlo (visibility-timeout 0) y mira cómo pasa a la DLQ.
