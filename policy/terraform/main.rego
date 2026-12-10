# Organisation rules for Terraform, checked with Conftest on the raw HCL (no AWS access needed).
# Trivy and Checkov cover generic AWS best practice; these are the rules this project refuses to break.
package main

import rego.v1

# Works for a single file and for `conftest test --combine` (a list of {path, contents}).
docs := [d.contents | some d in input] if is_array(input)

docs := [input] if not is_array(input)

resources(type) := [{"name": name, "body": body} |
	some doc in docs
	some name
	some body in doc.resource[type][name]
]

# RDS must be encrypted and private.
deny contains msg if {
	some r in resources("aws_db_instance")
	not r.body.storage_encrypted == true
	msg := sprintf("aws_db_instance.%s: storage_encrypted must be true", [r.name])
}

deny contains msg if {
	some r in resources("aws_db_instance")
	r.body.publicly_accessible == true
	msg := sprintf("aws_db_instance.%s: publicly_accessible must not be true", [r.name])
}

# Database passwords never live in code: RDS manages them in Secrets Manager.
deny contains msg if {
	some r in resources("aws_db_instance")
	r.body.password
	msg := sprintf("aws_db_instance.%s: set manage_master_user_password instead of password", [r.name])
}

# EC2 instances and launch templates must enforce IMDSv2.
deny contains msg if {
	some type in ["aws_instance", "aws_launch_template"]
	some r in resources(type)
	not imdsv2(r.body)
	msg := sprintf("%s.%s: metadata_options.http_tokens must be \"required\" (IMDSv2)", [type, r.name])
}

imdsv2(body) if {
	some m in body.metadata_options
	m.http_tokens == "required"
}

# SSH and Postgres must never be open to the whole internet.
deny contains msg if {
	some r in resources("aws_vpc_security_group_ingress_rule")
	r.body.cidr_ipv4 in {"0.0.0.0/0"}
	r.body.from_port in {22, 5432}
	msg := sprintf("aws_vpc_security_group_ingress_rule.%s: port %v must not be open to 0.0.0.0/0", [r.name, r.body.from_port])
}

# Every S3 bucket needs a public access block in the same module.
deny contains msg if {
	some r in resources("aws_s3_bucket")
	count(resources("aws_s3_bucket_public_access_block")) == 0
	msg := sprintf("aws_s3_bucket.%s: module has no aws_s3_bucket_public_access_block", [r.name])
}
