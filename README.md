# QEMU Lab Generator

Un **meta-prompt** riutilizzabile che, dato in pasto a un'AI (Claude, GPT, ecc.), genera un laboratorio QEMU completo e funzionante su **qualsiasi** argomento: firewall, Docker, networking, Kubernetes, storage, systemd e altro.

## Come funziona

```
lab-generator-prompt.md   ──>   AI   ──>   Progetto lab completo
     (meta-prompt)                         (script, test, demo, docs)
```

Il file `lab-generator-prompt.md` (~2400 righe) contiene:

| Sezione | Contenuto |
|---------|-----------|
| Part 1 | Istruzioni d'uso |
| Part 2 | Linee guida per l'AI |
| Part 3 | Framework Bash riutilizzabile (gestione VM, SSH, dischi, cloud-init) |
| Part 4 | Specifiche dei file da generare per ogni argomento |
| Part 5 | Stile del codice e best practice |
| Part 6 | Checklist di validazione |
| **Part 7** | **Il tuo argomento** — l'unica parte da personalizzare |

## Quick Start

### Metodo 1: Wizard interattivo (consigliato)

```bash
./new-lab.sh
```

Lo script chiede interattivamente:
- Nome del lab e slug
- Descrizione per il banner
- Numero di VM e dischi dati
- Distribuzione (ubuntu-24.04, debian-12, fedora-40, ...)
- Pacchetti da installare
- Health-check attivo/disattivo

Al termine crea una cartella `../<slug>-lab/` con il template pre-compilato. Resta da compilare manualmente le sezioni LAB_TOPICS, DEMOS, TESTS e THEORY (contrassegnate con `# TODO:`).

### Metodo 2: Manuale

1. Copia `lab-generator-prompt.md` in una nuova cartella
2. Vai alla **Part 7** in fondo al file e compila i campi
3. Dai l'intero file a un'AI con l'istruzione: _"Generate a complete QEMU lab project based on this template."_

## Cosa genera l'AI

Per ogni argomento, l'AI produce un progetto completo:

```
<slug>-lab/
├── <slug>-lab.sh            # Entry point con menu interattivo
├── scripts/
│   ├── config.sh            # Configurazione centralizzata
│   ├── vm-manager.sh        # Gestione VM (start/stop/snapshot)
│   ├── ssh-utils.sh         # Connessione SSH automatica
│   ├── disk-manager.sh      # Cloud-init e dischi dati
│   ├── health-monitor.sh    # Monitoraggio stato VM
│   ├── package.sh           # Impacchettamento lab
│   ├── <slug>-labs.sh       # Esercizi di laboratorio
│   └── theory.sh            # Sezioni teoriche con diagrammi ASCII
├── demos/
│   ├── demo-common.sh       # Funzioni comuni per le demo
│   └── demo-<topic>.sh      # Demo guidate passo-passo
├── tests/
│   ├── test-common.sh       # Framework di test
│   ├── test-<topic>.sh      # Test automatizzati
│   └── run-all-tests.sh     # Runner per tutti i test
├── inject/                  # File iniettati nella VM via cloud-init
├── docs/
│   └── cheatsheet.md        # Riferimento rapido comandi
└── README.md
```

## Funzionalita del template

- **Multi-VM**: supporto per lab con piu macchine virtuali
- **Multi-distro**: Ubuntu, Debian, Fedora, Rocky Linux, Alpine
- **Dischi dati**: fino a 4 dischi extra per lab su storage/RAID
- **Health-check**: monitoraggio periodico dello stato della VM
- **File injection**: iniezione di file nella VM tramite cloud-init
- **Autenticazione SSH**: accesso con chiave SSH (niente password)
- **Packaging**: impacchettamento del lab per distribuzione

## Requisiti

- Bash 4+ (per gli array associativi `declare -A`)
- QEMU/KVM
- cloud-image della distribuzione scelta

## Esempio

Creare un lab sul firewall:

```bash
./new-lab.sh
# Nome: Firewall Lab
# Pacchetti: iptables,tcpdump,nmap,nginx
# Health-check: 1
```

Compilare le sezioni `# TODO:` nel file generato, poi darlo a un'AI.

## Struttura del repository

```
.
├── lab-generator-prompt.md   # Il meta-prompt (template universale)
├── new-lab.sh                # Wizard interattivo per nuovo lab
└── README.md
```

## Licenza

MIT
