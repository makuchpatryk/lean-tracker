// k6 script behind `make load-barcode`: GET /v1/products/barcode/{code} against the hosted API (NFR-001: scan lookup at p95 <= 4 s).
// This is the API part of the scan; the camera and the app are measured on a device (deploy.md).
import http from 'k6/http';
import { check } from 'k6';

const base = __ENV.API_BASE_URL.replace(/\/+$/, '');
const codes = (__ENV.BARCODES || '5901234123457,3017620422003,5449000000996').split(',');

export const options = {
  vus: Number(__ENV.VUS || 5),
  duration: __ENV.DURATION || '30s',
  summaryTrendStats: ['avg', 'med', 'p(90)', 'p(95)', 'max'],
  thresholds: {
    // The run fails (exit code 99) when p95 of the successful requests is 4 s or more, or when more than 1% fail.
    'http_req_duration{expected_response:true}': ['p(95)<4000'],
    http_req_failed: ['rate<0.01'],
  },
};

export default function () {
  const code = codes[Math.floor(Math.random() * codes.length)];
  const res = http.get(`${base}/v1/products/barcode/${code}`, {
    headers: { Authorization: `Bearer ${__ENV.API_TOKEN}` },
  });
  check(res, { 'status is 200': (r) => r.status === 200 });
}
