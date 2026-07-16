JHubDemoDBService
-----------------

A DuckDB.jl based database service for deployment demos on JuliaHub.

![Diagram](diagram.jpg)

- `bin/main.jl` is the entrypoint for execution on JuliaHub platform
- A `Manifest.toml` needs to be generated before deploying this project. You can generate a `Manifest.toml` file by instantiating the Project.toml locally or on the JuliaHub IDE (recommended) by clicking "Launch" on the project page. The julia version used for instantiation should match the version on JuliaHub.
- Recommended to use instance type with at least 8GB memory.
- Serves on port 8081 so mention that in the project deployment settings so that the port is proxied correctly.
- **Reserve a DNS name from your "Preferences" page on JuliaHub. Use that DNS name for the project deployment. You need to select "reserved" in the project deployment settings for "DNS" then select the reserved name from the dropdown. Use this DNS name to connect to the database from other deployments.**

![DNS settings](dns_settings.png)

#### Health check

There is no HTTP response on `/` so clicking "Connect" won't give you a response. Try `/health` to check whether the service is running correctly.

#### Other services in this demo

- An instrument simulator that writes data to this database service [JHubDemoInstrumentSimulator](https://github.com/nkottary/JHubDemoInstrumentSimulator)
- A data processor that does some calculations: [JHubDemoDataProcessor](https://github.com/nkottary/JHubDemoDataProcessor)
- WebServer to display dashboard: [JHubDemoWebServer](https://github.com/nkottary/JHubDemoWebServer)
