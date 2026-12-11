{{/*
Application name
*/}}
{{- define "app.name" -}}
{{- .Values.app.name | default .Release.Name -}}
{{- end -}}

{{/*
Common labels
*/}}
{{- define "app.labels" -}}
app.kubernetes.io/name: {{ include "app.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{/*
Selector labels
*/}}
{{- define "app.selectorLabels" -}}
app: {{ include "app.name" . }}
{{- end -}}

{{/*
Namespace
*/}}
{{- define "app.namespace" -}}
{{- .Values.app.namespace | default .Release.Namespace -}}
{{- end -}}

{{/*
TLS secret name
*/}}
{{- define "app.tlsSecretName" -}}
{{- printf "%s-tls" (include "app.name" .) -}}
{{- end -}}

{{/*
Health check port
*/}}
{{- define "app.healthCheckPort" -}}
{{- .Values.healthCheck.port | default .Values.containerPort -}}
{{- end -}}
