
# Foreman Training - Teil 1 - Installation

In diesem Dokument wird eine Installation unter CentOS 9 Stream mit Hilfe von VirtualBox und vagrant beschrieben.

CentOS 9 Stream oder RHEL 9 sind die einzigen unterstuetzten Betriebssysteme fuer eine Katello4.20/Foreman3.18 Installation (<https://docs.theforeman.org/release/3.11/>).

Eine Foreman Installation ohne Katello kann auch auf RHEL 9 / CentOS Stream 9, Debian 12 oder Ubuntu 22 erfolgen.

Seit Foreman 3.19 besteht ausserdem die Moeglichkeit Foreman/Katello auf Basis von Containern auszurollen. Siehe https://docs.theforeman.org/3.19/Quickstart/index-containerized-katello.html
 
Fuer eine Installation auf einer existierenden VM bitte das Dokument [../01_installation_vm](../01_installation_vm) verwenden.
Achtung: eine so erzeugt VM kann nicht fuer das Training verwendet werden!

## KVM Installation

## Install required software

```command
sudo apt install libvirt-clients libvirt-daemon virt-install virt-viewer virt-manager cloud-utils
```

1. check that kvm driver is loaded `sudo lsmod | grep kvm`.
   either `kvm_intel` or `kvm_amd` must be loaded
1. check that user is member of `kvm` group `grep kvm /etc/group | grep $USER`

### prepare bridges

```command
sudo virsh net-start default
sudo virsh net-autostart default
sudo virsh net-define foreman-lab.xml
sudo virsh net-autostart foreman-lab
sudo virsh net-start foreman-lab
```

### Import almalinux image

```command
pushd /var/lib/libvirt/images
sudo curl -LO https://repo.almalinux.org/almalinux/9/cloud/x86_64/images/AlmaLinux-9-GenericCloud-latest.x86_64.qcow2
popd

sudo qemu-img create -f qcow2 -F qcow2 \
  -b /var/lib/libvirt/images/AlmaLinux-9-GenericCloud-latest.x86_64.qcow2 \
  /var/lib/libvirt/images/foreman-train.qcow2 80G
```

### Create image for cloud-init

Achtung! In `kvm/foreman-cloud-init/user-data` den eigenen public SSH Key hinterlegen!

```command
pushd kvm/foreman-cloud-init
sudo cloud-localds -N network-config /var/lib/libvirt/images/foreman-seed.iso user-data meta-data
popd
```

## VM starten


```command
sudo virt-install \
  --name foreman-train \
  --memory 16384 \
  --vcpus 4 \
  --os-variant almalinux9 \
  --import \
  --disk path=/var/lib/libvirt/images/foreman-train.qcow2,format=qcow2,bus=virtio \
  --disk path=/var/lib/libvirt/images/foreman-seed.iso,device=cdrom \
  --network network=default,model=virtio \
  --network network=foreman-lab,model=virtio \
  --graphics none \
  --noautoconsole
```

### get Foreman IP Address

```command
sudo virsh domifaddr foreman-train
```

Example output:

```text
 Name       MAC address          Protocol     Address
-------------------------------------------------------------------------------
 vnet2      52:54:00:44:86:22    ipv4         192.168.122.235/24
```

```command
export FOREMAN_IP=$(sudo virsh domifaddr foreman-train | grep ipv4 | awk '{ print $4 }' | cut -d '/' -f1)
```

### Cloud init cleanup

```command
sudo virsh change-media foreman-train sda --eject --config 2>/dev/null || \
sudo virsh detach-disk foreman-train /var/lib/libvirt/images/foreman-seed.iso --config
```

### Prepare Setup

```command
scp kvm/bootstrap_foreman.sh user@$FOREMAN_IP:
scp -r kvm/foreman_config user@$FOREMAN_IP:
```

### Run Setup

```command
ssh user@$FOREMAN_IP
sudo -i
bash /home/user/bootstrap_foreman.sh
```

## VM pruefen

Pruefen, ob eth1 Interface eine IP hat, `ip a`. Wenn nein: `ifup eth1`

Achtung:

Der Foreman Installer erwartet eine Namensauflösung innerhalb der VM.

In `/etc/hosts` sicherstellen, dass folgender Eintrag entfernt wird:

```text
127.0.1.1 foreman.betadots.training foreman
```

Der folgender Eintrag muss vorhanden sein:

```text
10.100.10.101 foreman.betadots.training foreman
```

Achtung 2:

Der Foreman Installer erwartet eine sauber konfigurierte locale: `export LANG=en_US.UTF-8`

Wenn man sich von einem Apple System aus eingeloggt hat, muss man eine Umgebungsvariable löschen: `unset LC_CTYPE`

## Foreman Installer

Achtung ab Version Foreman 3.4 and Katello 4.6! Tuning parameter!

<https://github.com/theforeman/foreman-installer/blob/develop/hooks/pre_commit/13-tuning.rb#L3>

| Tuning Policy     | min CPU Cores | min RAM | wie viele Hosts? |
| -------------------| --------------:| --------:| -----------------:|
| development       | 1             | 6       | ein paar         |
| default           | 4             | 20      | bis 5.000        |
| medium            | 8             | 32      | bis 10.000       |
| large             | 16            | 64      | bis 20.000       |
| extra-large       | 32            | 128     | bis 60.000       |
| extra-extra-large | 48+           | 256     | mehr als 60.000  |

Jetzt kann der Foreman Installer gestartet werden:

```command
foreman-installer --scenario katello -i --tuning development
```

Im interaktiven Modus können Komponenten hinzugefügt oder entfernt werden.
Wir nutzen den interaktiven Modus nur, um eine Übersicht über die Möglichkeiten uz erhalten.

```text
69. [✓] Configure foreman_proxy_plugin_remote_execution_script
```

Dann Punkt `Cancel run without Saving` auswaehlen.

Jetzt kann der Installer richtig gestartet werden:

```command
foreman-installer --scenario katello \
    --enable-foreman-plugin-remote-execution \
    --enable-foreman-proxy-plugin-remote-execution-script \
    --enable-foreman-cli-remote-execution \
    --enable-foreman-cli-tasks --enable-foreman-plugin-tasks \
    --tuning development
```

Die Installation dauert.
Nach einiger Zeit kommt eine Abschlussmeldung:

```text
    * Foreman is running at <https://foreman.betadots.training>
        Initial credentials are admin / iwhECcnoGS4sqGDc
    * To install an additional Foreman proxy on separate machine continue by running:

        foreman-proxy-certs-generate --foreman-proxy-fqdn "$FOREMAN_PROXY" --certs-tar "/root/$FOREMAN_PROXY-certs.tar"
    * Foreman Proxy is running at <https://foreman.betadots.training:9090>

    The full log is at /var/log/foreman-installer/katello.log
```

Falls man diese Ausgabe nicht gesichert hat und das Passwort verloren hat, kann man das initiale Passwort aus der Answer-Datei auslesen:

```command
grep initial_admin_password /etc/foreman-installer/scenarios.d/katello-answers.yaml
  initial_admin_password: <hier steht das initiale passwort>
```

Falls diese Datei nicht mehr vorhanden ist, kann man ein neues Admin Passwort setzen:

```command
foreman-rake permissions:reset
```

Man kann auch ein Passwort bei der Installation angeben:

```text
  --foreman-initial-admin-password p4ssw0rd
```

## Greenfield <-> Brownfield

Im Training gehen wir davon aus, dass Infrastruktur Komponenten, wie DHCP, DNS, TFTP bereits vorhanden sind.
Die Integration erfolgt üblicherweise über Parameter für den `foreman-installer`.

```command
foreman-installer --help
```

Im Training nehmen wir die Integration erst nach der Installation vor.

## Foreman

Einloggen als Admin mit dem Browser: [https://foreman.betadots.training](https://foreman.betadots.training)

Falls man die Sprache im Webinterface anpassen möchte, muss man Rechts Oben auf "Admin User" -> "Mein Account" klicken und "Sprache" neu setzen

## Trainings Erweiterungen

### Foreman/Ansible

Auf dem Foreman Server:

```command
foreman-installer --enable-foreman-plugin-ansible \
  --enable-foreman-proxy-plugin-ansible \
  --enable-foreman-cli-ansible
```

Auf einem zusätzlichen Smart-Proxy (NICHT im Training!):

```command
foreman-installer
  --no-enable-foreman \
  --no-enable-katello \
  --scenario foreman-proxy-content \
  --enable-foreman-proxy-plugin-ansible
```

### Foreman/Puppet

Aktivierung von Puppet auf dem Foreman Server mit Hilfe von installer Optionen:

```command
foreman-installer --enable-foreman-plugin-puppet \
  --enable-foreman-cli-puppet \
  --foreman-proxy-puppet true \
  --foreman-proxy-puppetca true \
  --enable-puppet \
  --puppet-server true \
  --puppet-client-package openvox-agent \
  --puppet-server-package openvox-server \
  --puppet-server-foreman-ssl-ca /etc/pki/katello/puppet/puppet_client_ca.crt \
  --puppet-server-foreman-ssl-cert /etc/pki/katello/puppet/puppet_client.crt \
  --puppet-server-foreman-ssl-key /etc/pki/katello/puppet/puppet_client.key
```

Aktivierung von Puppet auf einem zusätzlichen Smart-Proxy (NICHT im Training!):

```command
foreman-installer --scenario foreman-proxy-content \
  --foreman-proxy-puppet true \
  --foreman-proxy-puppetca true \
  --enable-puppet \
  --puppet-server true \
  --puppet-client-package openvox-agent \
  --puppet-server-package openvox-server \
  --puppet-server-foreman-ssl-ca /etc/pki/katello/puppet/puppet_client_ca.crt \
  --puppet-server-foreman-ssl-cert /etc/pki/katello/puppet/puppet_client.crt \
  --puppet-server-foreman-ssl-key /etc/pki/katello/puppet/puppet_client.key \
  --puppet-server-foreman-url "foreman.example.com"
```

## SSH Remote Execution

Die Remote Execution erfolgt über Smart Proxy.

Dazu muss der Foreman-Proxy User einen SSH Key haben, der in der Infrastruktur verteilt werden muss.

Lösung 1: manuelles kopieren vom Smart-Proxy - NICHT im Training

```command
su - foreman-proxy
ssh-copy-id -i /var/lib/foreman-proxy/ssh/id_rsa_foreman_proxy.pub `root@target.example.com`
exit
```

Prüfen der Verbindung:

```command
su - foreman-proxy
ssh -i /var/lib/foreman-proxy/ssh/id_rsa_foreman_proxy root@target.example.com
exit
```

Lösung 2: Foreman SmartProxy API - das wollen wir machen!

Auf dem Ziel System (in unserem Fall der Foreman Server):

```command
su - foreman-proxy -s /bin/bash
mkdir ~/.ssh
curl https://foreman.betadots.training:9090/ssh/pubkey >> ~/.ssh/authorized_keys
chmod 700 ~/.ssh
chmod 600 ~/.ssh/authorized_keys
exit
```

Lösung 3: Kickstart Template

Bei einer Neuinstallation über Netzwerk (PXE Boot) kann man das hinterlegen des SSH Keys automatisieren.

Das machen wir, wenn wir zum Thema 'Provisioning' kommen.

## Installation Foreman Content Smart-Proxy

Für die Installation eines Systems als Foreman Content Smart-Proxy benötigen wir Content und einen Activation Key.

Dies wird unter Punkt 02_content durchgeführt.
Hier sind nur ein paar Schritte aufgelistet.

Generelle Anleitung:

Im Foreman Web UI:

```text
    Hosts
      -> Register Host
        -> Generate
```

Hier wird ein Kommando erzeugt, welches kopiert und auf dem Smart-Proxy ausgeführt wird.

Danach muss die Subscription konfiguriert werden (nur Demo, kommt später):

```command
subscription-manager config \
  --rhsm.baseurl=<https://loadbalancer.example.com/pulp/content> \
  --server.hostname=loadbalancer.example.com
```

## Konfiguration von Diensten

Nun muessen die Infrastruktur-Dienste konfiguriert werden.
Wir nutzen im Training dafuer Puppet Manifeste, die lokal deployed werden (machen!!):

```command
puppet apply /home/user/foreman_config/foreman_config.pp
```

## Konfiguration Namensaufloesung

Namensauflösung prüfen: `dig heise.de`

Bitte prüfen, dass relativ am Ende die folgende Ausgabe steht: `SERVER: 10.100.10.101#53(10.100.10.101)`

Wenn das Kommando keine IP zurückliefert, muss in `/etc/named.conf` der Forwarder Eintrag geprüft und passend gesetzt werden.

z.B. (Auszug) [vagrant/config_files/named.conf](vagrant/config_files/named.conf)

```config
    ...
    options {
      listen-on port 53 { any; };
      directory       "/var/named";
      allow-query     { any; };
      dnssec-enable   no;
      forwarders      { 192.168.1.5; }; <- Anpassen z.B. auf internen DNS Server
    };
    ...
```

Nach der Änderung an der Config Datei muss das `puppet apply /vagrant_foreman/scripts/foreman_config.pp` erneut ausgeführt werden.

Weitermachen, wenn die Namensauflösung funktioniert.

## Foreman Web Interface

Einloggen als Admin mit dem Browser: [https://foreman.betadots.training](https://foreman.betadots.training)

### Puppet 8 konfigurieren

Wir möchten gerne Puppet 8 nutzen.
Dafür muss eine globale Variable gesetzt werden:

```text
    Foreman Login
      -> Configure
        -> Global Parameters
          -> Create Parameter
```

Name: enable-puppet8

Type: Boolean

Value: true

# Foreman Smart Proxies

Smart-Proxy ist ein Service, der auf einem System laeuft, welches Infrastruktur Komponenten bereitstellt.
Dazu gehoeren zum Beispiel:

- Repository Server (pulp)
- Puppet Server
- Ansible Executor
- DHCP Server
- TFTP Server
- DNS Server
- Remote Execution

## Konfiguration Smart Proxy

Die Einrichtung erfolgt mit Hilfe des Foreman Installers. Im nächsten Schritt werden wir verschiedene Basis Dienste am Smart Proxy integrieren.

In diesem Setup simulieren wir eine bestehende Infrastruktur!
Aus diesem Grund werden die Basis-Dienste NICHT vom Foreman Installer installiert und konfiguriert.
Dies erreichen wir bei jedem Dienst über den Schalter `--foreman-proxy-<service>-managed false`.

Hinweis: wir aktivieren den Smart Proxy auf dem Foreman Server. Wenn man weitere Content Proxies einrichten möchte muss man auf dem System das Foreman und das Katello Repository einbinden und das `foreman-installer` Paket installieren.

### DHCPD

```command
foreman-installer --foreman-proxy-dhcp true \
    --foreman-proxy-dhcp-config /etc/dhcp/dhcpd.conf \
    --foreman-proxy-dhcp-leases /var/lib/dhcpd/dhcpd.leases \
    --foreman-proxy-dhcp-omapi-port 7911 \
    --foreman-proxy-dhcp-server 10.100.10.101 \
    --foreman-proxy-dhcp-interface eth1 \
    --foreman-proxy-dhcp-managed false \
    --foreman-proxy-dhcp-provider isc
```

### DNS

```command
foreman-installer --foreman-proxy-dns true \
    --foreman-proxy-dns-provider nsupdate \
    --foreman-proxy-dns-ttl 86400 \
    --foreman-proxy-dns-managed false \
    --foreman-proxy-dns-server 127.0.0.1 \
    --foreman-proxy-keyfile /etc/rndc.key
```

### TFTP

```command
foreman-installer --foreman-proxy-tftp true \
    --foreman-proxy-tftp-managed false \
    --foreman-proxy-tftp-root /tftpboot/ \
    --foreman-proxy-tftp-servername foreman.betadots.training
```

Die Einstellungen für Smart Proxies koennen im Webinterface analysiert werden:

```text
    Foreman Login
      -> Infrastructure
        -> Smart proxies
```

Im Menu rechts oben finde man Actions:

```text
    Actions
      -> Refresh
```

Klick auf 'foreman.betadots.training'

Auf aktive Services und Fehler pruefen.

Weiter geht es mit [Teil 2 Content](../02_content)
