FROM alpine:3.20

RUN apk add --no-cache iproute2 curl tcpdump bind-tools traceroute

COPY images/client/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
