# Scriptium Compose
 Repository of Docker compose for [Scriptium](https://github.com/scriptium-project). Universal Theology Library.
 
This repository consists of predefined docker-compose files and orchestration commands to manage the entire Scriptium ecosystem.

📋 Prerequisites

Before starting, ensure you have the following installed:

- Docker & Docker Compose (Latest version)
- Node.js v24+ & npm (To initialize the frontend)
- GNU Make (To run the shorthand commands)
- Git

Initialize **this repository only**:

```bash
git clone https://github.com/kaanoz/scriptium-compose.git
cd scriptium-compose
```

For other parts of scriptium check out our [Frontend](https://github.com/kaanoz1/scriptium-frontend), [Backend](https://github.com/kaanoz1/scriptium-backend) and [Discord Bot](https://github.com/kaanoz1/scriptium-discord-bot).

For all in one go with **Docker**. Execute this command:


```bash
# Clone all projects.
mkdir scriptium
cd scriptium

git clone https://github.com/kaanoz1/scriptium-compose.git
git clone https://github.com/kaanoz1/scriptium-backend.git
git clone https://github.com/kaanoz1/scriptium-frontend.git
git clone https://github.com/kaanoz1/scriptium-discord-bot.git

# Initialize Frontend
cd scriptium-frontend 
npm install
cd ..

# Configuration
cd scriptium-compose
make setup
```

`make setup` creates `envs/.env.preproduction` and `envs/.env.production` from `envs/.env.example`. Fill in their values.

The Discord bot does not start without `DISCORD_TOKEN`, `SCRIPTIUM_API_URL` and `SCRIPTIUM_SITE_URL`. Its container resolves names through 1.1.1.1 and 8.8.8.8, because some ISPs block Discord at the DNS level.

Build and run the whole project:

```bash
make build && make up
```

## Commands

Run `make` to list every command. Commands target preproduction by default. Add `ENV=prod` for production and `S=<service>` (`db`, `backend`, `frontend`, `discord-bot`, `ollama`) to limit a command to one service:

```bash
make up ENV=prod             # start production
make logs S=backend          # follow backend logs
make build ENV=prod S=frontend
```

| Command | Description |
|---|---|
| `build`, `rebuild`, `up`, `down`, `restart`, `reboot`, `logs`, `ps` | Usual Docker Compose actions |
| `deploy` | Pull images, build and start, removing stale containers |
| `update` | Pull this repo, backend, frontend and Discord bot, rebuild their images and recreate the containers whose image changed. Data is kept |
| `config` | Validate the merged compose configuration |
| `db-backup` | Dump the database to `backups/` |
| `db-restore FILE=backups/<file>.dump` | Restore a dump (asks first) |
| `psql`, `shell` | Open a database or container shell |
| `ollama-models` | List the models Ollama has pulled |
| `down-v` | Also delete volumes: the database and models (asks first, `YES=1` skips the prompt) |

Older names such as `make up-pre` and `make build-backend-prod` still work.

## Database access in production

Production publishes Postgres on the server's loopback only (`127.0.0.1:5432`), so it is never reachable from the internet. To connect from another machine, open an SSH tunnel and point the client at the local end:

```bash
ssh -N -L 15432:127.0.0.1:5432 user@server   # then connect to localhost:15432
```

A client running in Docker on Linux cannot reach the tunnel through `localhost`. Bind the tunnel to the Docker bridge instead and use `host.docker.internal:15432` in the client:

```bash
ssh -N -L 172.17.0.1:15432:127.0.0.1:5432 user@server
```

For backups no tunnel is needed: `make db-backup ENV=prod`.

## Repository Links:

- [Frontend (Nextjs/React)](https://github.com/kaanoz1/scriptium-frontend)
- [Backend (.NET 10)](https://github.com/kaanoz1/scriptium-backend)
- [Discord Bot (Rust)](https://github.com/kaanoz1/scriptium-discord-bot)


## 📄 License

This project is licensed under the [MIT License](LICENCE) on behalf of Scriptium.




