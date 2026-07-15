module DBService

using HTTP, JSON3, StructTypes, DuckDB, DBInterface, Dates

const DB_LOCK = ReentrantLock()
const TS_FORMAT = dateformat"yyyy-mm-ddTHH:MM:SS.sss"

struct Reading
    instrument_id::String
    timestamp::String
    value::Float64
end
StructTypes.StructType(::Type{Reading}) = StructTypes.Struct()

struct ProcessedReading
    instrument_id::String
    timestamp::String
    rolling_avg::Float64
    rolling_min::Float64
    rolling_max::Float64
    window_size::Int
end
StructTypes.StructType(::Type{ProcessedReading}) = StructTypes.Struct()

parse_ts(s::AbstractString) = DateTime(s, TS_FORMAT)
format_ts(t::DateTime) = Dates.format(t, TS_FORMAT)

function init_db(path::AbstractString)
    con = DBInterface.connect(DuckDB.DB, path)
    DBInterface.execute(con, """
        CREATE TABLE IF NOT EXISTS raw_readings (
            instrument_id VARCHAR,
            ts TIMESTAMP,
            value DOUBLE
        )
    """)
    DBInterface.execute(con, """
        CREATE TABLE IF NOT EXISTS processed_readings (
            instrument_id VARCHAR,
            ts TIMESTAMP,
            rolling_avg DOUBLE,
            rolling_min DOUBLE,
            rolling_max DOUBLE,
            window_size INTEGER
        )
    """)
    return con
end

json_response(status, body) =
    HTTP.Response(status, ["Content-Type" => "application/json"], JSON3.write(body))

# Wraps a handler so unexpected errors (bad JSON, missing fields, bad query
# params) come back as a 400 instead of tearing down the connection.
function safe_handler(f)
    return function (req::HTTP.Request)
        try
            return f(req)
        catch e
            @warn "request failed" exception = (e, catch_backtrace())
            return json_response(400, (error = sprint(showerror, e),))
        end
    end
end

function handle_ingest(con, req::HTTP.Request)
    reading = JSON3.read(String(req.body), Reading)
    ts = parse_ts(reading.timestamp)
    lock(DB_LOCK) do
        DBInterface.execute(con, "INSERT INTO raw_readings VALUES (?, ?, ?)",
            (reading.instrument_id, ts, reading.value))
    end
    return json_response(201, (status = "ok",))
end

function handle_get_raw(con, req::HTTP.Request)
    params = HTTP.queryparams(HTTP.URI(req.target))
    instrument_id = get(params, "instrument_id", nothing)
    since = get(params, "since", nothing)
    limit = parse(Int, get(params, "limit", "500"))

    query = "SELECT instrument_id, ts, value FROM raw_readings WHERE 1=1"
    args = Any[]
    if instrument_id !== nothing
        query *= " AND instrument_id = ?"
        push!(args, instrument_id)
    end
    if since !== nothing
        query *= " AND ts > ?"
        push!(args, parse_ts(since))
    end
    query *= " ORDER BY ts LIMIT ?"
    push!(args, limit)

    rows = lock(DB_LOCK) do
        result = DBInterface.execute(con, query, args)
        [(instrument_id = r.instrument_id, timestamp = format_ts(r.ts), value = r.value)
         for r in result]
    end
    return json_response(200, rows)
end

function handle_post_processed(con, req::HTTP.Request)
    p = JSON3.read(String(req.body), ProcessedReading)
    ts = parse_ts(p.timestamp)
    lock(DB_LOCK) do
        DBInterface.execute(con, "INSERT INTO processed_readings VALUES (?, ?, ?, ?, ?, ?)",
            (p.instrument_id, ts, p.rolling_avg, p.rolling_min, p.rolling_max, p.window_size))
    end
    return json_response(201, (status = "ok",))
end

function handle_get_processed(con, req::HTTP.Request)
    params = HTTP.queryparams(HTTP.URI(req.target))
    instrument_id = get(params, "instrument_id", nothing)
    since = get(params, "since", nothing)
    limit = parse(Int, get(params, "limit", "500"))

    query = "SELECT instrument_id, ts, rolling_avg, rolling_min, rolling_max, window_size " *
            "FROM processed_readings WHERE 1=1"
    args = Any[]
    if instrument_id !== nothing
        query *= " AND instrument_id = ?"
        push!(args, instrument_id)
    end
    if since !== nothing
        query *= " AND ts > ?"
        push!(args, parse_ts(since))
    end
    query *= " ORDER BY ts LIMIT ?"
    push!(args, limit)

    rows = lock(DB_LOCK) do
        result = DBInterface.execute(con, query, args)
        [(instrument_id = r.instrument_id, timestamp = format_ts(r.ts),
          rolling_avg = r.rolling_avg, rolling_min = r.rolling_min,
          rolling_max = r.rolling_max, window_size = r.window_size) for r in result]
    end
    return json_response(200, rows)
end

function build_router(con)
    router = HTTP.Router()
    HTTP.register!(router, "GET", "/health", safe_handler(req -> json_response(200, (status = "ok",))))
    HTTP.register!(router, "POST", "/ingest", safe_handler(req -> handle_ingest(con, req)))
    HTTP.register!(router, "GET", "/raw", safe_handler(req -> handle_get_raw(con, req)))
    HTTP.register!(router, "POST", "/processed", safe_handler(req -> handle_post_processed(con, req)))
    HTTP.register!(router, "GET", "/processed", safe_handler(req -> handle_get_processed(con, req)))
    return router
end

function main()
    db_path = get(ENV, "DBSERVICE_DB_PATH", "readings.duckdb")
    port = parse(Int, get(ENV, "DBSERVICE_PORT", "8081"))
    con = init_db(db_path)
    router = build_router(con)
    @info "DBService listening" port db_path
    HTTP.serve(router, "0.0.0.0", port)
end

end # module DBService
