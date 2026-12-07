#!/bin/bash
# Reglas de UFW aplicadas en srv-backup (R10F02)
ufw default deny incoming
ufw default allow outgoing
ufw allow from 10.10.99.50 to any port 22 proto tcp comment "SSH admin-gui"
ufw allow from 10.10.200.0/24 to any port 22 proto tcp comment "SSH VPN administracion"
ufw allow from 10.10.99.10 to any port 22 proto tcp comment "SSH srv-servicios copias"
ufw enable
