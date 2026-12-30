#!/bin/sh
# Logs and alerts of the hosted API in Google Cloud (AD23). Run by the owner with `make gcp-observability`, with their
# own gcloud login; the Monitoring API must be enabled. Safe to repeat: it finds what it made before by name and
# updates it (the uptime check stays as it is).
#
# It sets up:
# - an exclusion in the log sink _Default: the request log Cloud Run writes for /v1/products/ is not stored, because its
#   URL holds the search words and the barcode. The API's own access log has the route without them.
# - an uptime check of /v1/health every 15 minutes (the longest period; each call can wake the service up),
# - two mail alerts: the health check fails, the API answers 5xx.
#
# GCP_PROJECT_ID     the Google Cloud project
# GCP_REGION         the region of the Cloud Run service
# CLOUD_RUN_SERVICE  the name of the service
# ALERT_EMAIL        where the alerts go; it is stored only in Google Cloud
set -eu

: "${GCP_PROJECT_ID:?GCP_PROJECT_ID is required}"
: "${GCP_REGION:?GCP_REGION is required}"
: "${CLOUD_RUN_SERVICE:?CLOUD_RUN_SERVICE is required}"
: "${ALERT_EMAIL:?ALERT_EMAIL is required}"

# find_name <lines "name,key"> <key>: the resource name of the first line with exactly that key. The lists are read into
# a variable first, so a failed gcloud call stops the script instead of looking like an empty list (and a duplicate).
find_name() { printf '%s\n' "$1" | awk -F, -v key="$2" '$2 == key { print $1; exit }'; }

echo "log exclusion"
exclusion="$CLOUD_RUN_SERVICE-product-requests"
exclusions=$(gcloud logging sinks describe _Default --project "$GCP_PROJECT_ID" --format 'value(exclusions[].name)')
if printf '%s\n' "$exclusions" | tr ';' '\n' | grep -qx "$exclusion"; then
  action=--update-exclusion
else
  action=--add-exclusion
fi
# gcloud splits this value at commas, so the filter must not hold any.
filter="log_id(\"run.googleapis.com/requests\") AND resource.type=\"cloud_run_revision\""
filter="$filter AND resource.labels.service_name=\"$CLOUD_RUN_SERVICE\" AND httpRequest.requestUrl:\"/v1/products/\""
gcloud logging sinks update _Default --project "$GCP_PROJECT_ID" "$action=name=$exclusion,filter=$filter"

# The exclusion works before the first deploy; the rest needs the address of the service.
url=$(gcloud run services describe "$CLOUD_RUN_SERVICE" --region "$GCP_REGION" --project "$GCP_PROJECT_ID" \
  --format 'value(status.url)') || { echo "no service $CLOUD_RUN_SERVICE yet: run Deploy API, then repeat this script" >&2; exit 1; }

echo "mail channel"
channels=$(gcloud beta monitoring channels list --project "$GCP_PROJECT_ID" --type email \
  --format 'csv[no-heading](name,labels.email_address)')
channel=$(find_name "$channels" "$ALERT_EMAIL")
if [ -z "$channel" ]; then
  channel=$(gcloud beta monitoring channels create --project "$GCP_PROJECT_ID" --type email \
    --display-name "$CLOUD_RUN_SERVICE alerts" --channel-labels "email_address=$ALERT_EMAIL" --format 'value(name)')
fi

echo "uptime check"
check_name="$CLOUD_RUN_SERVICE health"
checks=$(gcloud monitoring uptime list-configs --project "$GCP_PROJECT_ID" --format 'csv[no-heading](name,displayName)')
check=$(find_name "$checks" "$check_name")
if [ -z "$check" ]; then
  check=$(gcloud monitoring uptime create "$check_name" --project "$GCP_PROJECT_ID" --resource-type uptime-url \
    --resource-labels "host=${url#https://},project_id=$GCP_PROJECT_ID" --protocol https --validate-ssl true \
    --path /v1/health --period 15 --format 'value(name)')
fi

policies=$(gcloud monitoring policies list --project "$GCP_PROJECT_ID" --format 'csv[no-heading](name,displayName)')

# apply_policy <display name> <policy as YAML>: replaces the policy with that name or creates it.
apply_policy() {
  echo "alert: $1"
  policy=$(find_name "$policies" "$1")
  if [ -n "$policy" ]; then
    gcloud monitoring policies update "$policy" --project "$GCP_PROJECT_ID" --policy "$2"
  else
    gcloud monitoring policies create --project "$GCP_PROJECT_ID" --policy "$2"
  fi
}

# Two or more regions must fail, so one bad network path sends no mail. The window of 20 minutes covers the 15 between
# two checks.
health_alert="$CLOUD_RUN_SERVICE health check fails"
apply_policy "$health_alert" "
displayName: '$health_alert'
combiner: OR
notificationChannels: ['$channel']
conditions:
- displayName: '/v1/health fails in two or more regions'
  conditionThreshold:
    filter: 'resource.type=\"uptime_url\" AND metric.type=\"monitoring.googleapis.com/uptime_check/check_passed\" AND metric.labels.check_id=\"${check##*/}\"'
    aggregations:
    - alignmentPeriod: 1200s
      perSeriesAligner: ALIGN_NEXT_OLDER
      crossSeriesReducer: REDUCE_COUNT_FALSE
      groupByFields: ['resource.label.*']
    comparison: COMPARISON_GT
    thresholdValue: 1
    duration: 60s
    trigger: {count: 1}
"

# One 5xx is enough. An incident closes after 30 minutes without data (the shortest time), because the metric has no
# points without requests and an open incident sends no new mail.
errors_alert="$CLOUD_RUN_SERVICE answers 5xx"
apply_policy "$errors_alert" "
displayName: '$errors_alert'
combiner: OR
notificationChannels: ['$channel']
conditions:
- displayName: 'at least one 5xx in 5 minutes'
  conditionThreshold:
    filter: 'resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"$CLOUD_RUN_SERVICE\" AND metric.type=\"run.googleapis.com/request_count\" AND metric.labels.response_code_class=\"5xx\"'
    aggregations:
    - alignmentPeriod: 300s
      perSeriesAligner: ALIGN_DELTA
      crossSeriesReducer: REDUCE_SUM
    comparison: COMPARISON_GT
    thresholdValue: 0
    duration: 0s
    trigger: {count: 1}
alertStrategy:
  autoClose: 1800s
"
echo "done"
