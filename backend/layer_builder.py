import subprocess, boto3, os, zipfile, json

def lambda_handler(event, context):
    # Install packages into /tmp
    subprocess.run([
        "pip", "install",
        "requests", "tavily-python",
        "-t", "/tmp/python"
    ], check=True)

    # Zip the /tmp/python folder
    zip_path = "/tmp/dependencies_layer.zip"
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as zf:
        for root, dirs, files in os.walk("/tmp/python"):
            for file in files:
                filepath = os.path.join(root, file)
                arcname = os.path.relpath(filepath, "/tmp")
                zf.write(filepath, arcname)

    # Upload zip to S3
    s3 = boto3.client("s3")
    bucket = event["bucket_name"]
    s3.upload_file(zip_path, bucket, "dependencies_layer.zip")

    # Publish as a Lambda Layer
    lambda_client = boto3.client("lambda")
    response = lambda_client.publish_layer_version(
        LayerName="research-dependencies",
        Content={"S3Bucket": bucket, "S3Key": "dependencies_layer.zip"},
        CompatibleRuntimes=["python3.14"],
    )

    return {
        "statusCode": 200,
        "layer_arn": response["LayerVersionArn"],
        "message": "Layer created successfully!"
    }