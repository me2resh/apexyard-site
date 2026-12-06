# Runbook: apexyard.ai production

This runbook tells the owner what to do when a production alarm for https://apexyard.ai/ fires.
It also tells the owner how to check a deploy and how to roll back.
The deploy tree does not publish the `docs/` folder, so this file stays private to the repository.

## What monitors the site

The monitoring is in the `stacks/workload/apexscript-prod/apexyard-site` stack in the infrastructure repository (GH-293, file `monitoring.tf`).
The stack creates these resources in account `340541183783`, region `us-east-1`:

| Resource | Name | What it does |
|---|---|---|
| Route 53 health check | `apexyard-site-apexyard-ai` | Requests `https://apexyard.ai/` every 30 seconds. It fails when the page does not hold the text `ApexYard`. |
| CloudWatch alarm | `apexyard-site-down` | Fires when the health check fails for 3 minutes. Missing data counts as a failure. It also sends an OK message on recovery. |
| CloudWatch alarm | `apexyard-site-cloudfront-5xx` | Fires when the CloudFront 5xx error rate is above 5 percent for 5 minutes. |
| SNS topic | `apexyard-site-alarms` | Sends each alarm by email to the address in `alarm_email_address` (default `hello@apexscript.com`). |

The email subscription stays pending until the owner clicks the AWS confirmation link in the first email.
No alarm email arrives before that.

## When `apexyard-site-down` fires

1. Open https://apexyard.ai/ in a browser.
2. If the page loads and shows ApexYard, wait 5 minutes for the OK message. A short regional failure can cause a single alarm.
3. If the page does not load, check the AWS Health Dashboard for CloudFront, S3 or Route 53 events.
4. Run `curl -sI https://apexyard.ai/` and record the status code and the `x-cache` header.
5. If the status is 403 or 404 for `/`, check that `index.html` is in the `apexyard-site-prod` bucket.
6. If `index.html` is missing or wrong, roll back. See "Roll back a deploy" below.
7. If the status is 5xx, follow the steps for `apexyard-site-cloudfront-5xx`.
8. If DNS does not resolve, check the ALIAS records in the DNS stack of the infrastructure repository.

## When `apexyard-site-cloudfront-5xx` fires

1. Open the CloudFront console and select the distribution with the alias `apexyard.ai`.
2. Open the Monitoring tab. Find the time and the error codes of the 5xx responses.
3. Check the access logs in the `apexyard-site-prod-logs-340541183783` bucket, prefix `apexyard-site/`. The logs stay for 90 days.
4. If the errors started after a deploy or an infrastructure change, roll back that change.
5. If the errors come from AWS, record the AWS Health Dashboard event and wait for the AWS fix.

## Check a deploy

The `Deploy to AWS (staging then production)` workflow (`.github/workflows/deploy-aws.yml`) deploys production from `main` only.
A push to `main` starts the workflow.
The `approve production` job then waits for a required reviewer on the GitHub `production` environment.

After each production deploy, do these checks:

1. Run `curl -s -o /dev/null -w '%{http_code}\n' https://apexyard.ai/`. Expect `200`.
2. Run the same command for `/privacy`. Expect `200`.
3. Run it for `/CLAUDE.md`, `/netlify.toml` and `/index.md.gen`. Expect `404` for each.
4. Open the home page in a private browser window. Make sure that the cookie banner shows.
5. In the browser network panel, make sure that no request goes to Google before you press Accept.

## Roll back a deploy

Use the normal pull request path. Do not change the bucket by hand unless the site is down and the workflow cannot run.

1. Revert the bad commit on a new branch from `main`.
2. Open a pull request to `main`. Get the review and merge it.
3. Approve the `approve production` job in the workflow run.
4. Do the checks in "Check a deploy".

If the workflow cannot run and the site is down, the owner can restore old object versions.
The `apexyard-site-prod` bucket has versioning on.
Restore the previous version of each bad object in the S3 console.
Then create a CloudFront invalidation for `/*`.
Record each manual change in the incident notes, and then make `main` match the bucket.

## Where to record an incident

Open an issue in me2resh/apexyard-site for each incident.
Write the start time, the alarm, the cause, the fix and the end time in UTC.
