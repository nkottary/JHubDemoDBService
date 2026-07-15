JHubDemoDBService
-----------------

A DuckDB.jl based database service for deployment demos on JuliaHub.

![Diagram](diagram.jpg)

- `bin/main.jl` is the entrypoint for execution on JuliaHub platform
- A `Manifest.toml` needs to be generated before deploying this project. You can generate a `Manifest.toml` file by instantiating the Project.toml locally or on the JuliaHub IDE (recommended) by clicking "Launch" on the project page. The julia version used for instantiation should match the version on JuliaHub.
- Recommended to use instance type with at least 8GB memory.
- Serves on port 8081 so mention that in the project deployment settings so that the port is proxied correctly.

#### Health check

There is no HTTP response on `/` so clicking "Connect" won't give you a response. Try `/health` to check whether the service is running correctly.
