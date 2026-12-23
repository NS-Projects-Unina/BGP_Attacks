FROM quay.io/frrouting/frr:10.7.1

ARG ROUTER=r1

COPY configs/${ROUTER}/daemons /etc/frr/daemons
COPY configs/${ROUTER}/vtysh.conf /etc/frr/vtysh.conf
COPY configs/${ROUTER}/frr.conf /etc/frr/frr.conf
COPY images/router/router-entrypoint.sh /router-entrypoint.sh

USER root
RUN chmod +x /router-entrypoint.sh \
    && chown -R frr:frr /etc/frr \
    && chmod 640 /etc/frr/daemons /etc/frr/frr.conf \
    && chmod 644 /etc/frr/vtysh.conf

ENTRYPOINT ["/router-entrypoint.sh"]
CMD ["/usr/lib/frr/docker-start"]
