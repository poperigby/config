set -eo pipefail

slskd_host="${SLSKD_HOST?SLSKD_HOST must be set}"
api_key=$(cat "${SLSKD_API_KEY_FILE?SLSKD_API_KEY must be set}")
namespace="${WG_NAMESPACE?WG_NAMESPACE must be set}"

read_current_port() {
    local response status body
    response=$(printf 'X-API-Key: %s\n' "$api_key" | ip netns exec "${namespace}" curl -s -w '\n%{http_code}' \
        -H @- "$slskd_host/api/v0/options")
    status=$(echo "$response" | tail -n1)
    body=$(echo "$response" | sed '$d')

    if [ "$status" != "200" ]; then
        echo "Failed to read slskd options (HTTP $status): $body" >&2
        return 1
    fi

    echo "$body" | jq '.soulseek.listenPort'
}

update_port() {
    local port response status body
    port="$1"
    response=$(printf 'X-API-Key: %s\n' "$api_key" | ip netns exec "${namespace}" curl -s -w '\n%{http_code}' \
        -H @- -H "Content-Type: application/json" \
        --request PATCH --data "{\"soulseek\":{\"listenPort\":$port}}" \
        "$slskd_host/api/v0/options")
    status=$(echo "$response" | tail -n1)
    body=$(echo "$response" | sed '$d')

    if [ "$status" != "200" ] && [ "$status" != "204" ]; then
        echo "Failed to update slskd listen port to $port (HTTP $status): $body" >&2
        return 1
    fi

    echo "Updated slskd listen port to $port (HTTP $status)"
}

# slskd's API isn't listening immediately after its unit starts, so wait for it.
deadline=$((SECONDS + 120))
until CURRENT_PORT=$(read_current_port 2>/dev/null); do
    if [ "$SECONDS" -ge "$deadline" ]; then
        echo "Timed out waiting for slskd API" >&2
        exit 1
    fi
    echo "Waiting for slskd API..."
    sleep 2
done

while true; do
    UDP_OUT=$(ip netns exec "${namespace}" natpmpc -a 1 0 udp 60 -g 10.2.0.1)
    ip netns exec "${namespace}" natpmpc -a 1 0 tcp 60 -g 10.2.0.1

    PORT=$(echo "$UDP_OUT" | grep "Mapped public port" | awk '{print $4}')

    if [ -z "$PORT" ]; then
        echo "Failed to get port, is the tunnel up?"
        sleep 5
        continue
    fi

    if [ "$PORT" != "$CURRENT_PORT" ]; then
        echo "Port changed: $CURRENT_PORT -> $PORT, updating slskd..."
        if update_port "$PORT"; then
            CURRENT_PORT=$PORT
        fi
    fi

    sleep 45
done
