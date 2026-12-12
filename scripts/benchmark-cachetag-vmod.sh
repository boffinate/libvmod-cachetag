#!/bin/sh
set -eu

usage() {
	cat <<'EOF'
Usage: scripts/benchmark-cachetag-vmod.sh [VINYL_CACHE_SRC]

Build Vinyl Cache and this repository as a standalone VMOD in Docker, generate
VTC benchmark workloads, and record process metrics plus VMOD/xkey VSC counters.
This script does not copy files into the Vinyl source tree.

Environment:
  VINYL_CACHE_SRC       Vinyl Cache source checkout (default: ../vinyl-cache)
  BUILD_DIR             Host build cache directory (default:
                        /private/tmp/libvmod-cachetag-bench, or /tmp equivalent)
  RESULTS_DIR           Host result directory (default:
                        benchmarks/results/<timestamp>)
  VINYL_DOCKER_IMAGE    Docker image with Vinyl build dependencies
                        (default: vinyl-cache-ubuntu-build)
  DOCKER                Docker command to run the benchmark container
                        (default: docker)
  DOCKER_RUN_ARGS       Extra arguments for docker run, for example
                        '--cap-add PERFMON' for hardware perf counters
                        (default: empty). Fellow rows also add
                        seccomp=unconfined so the Docker profile cannot block
                        io_uring syscalls.
  BENCH_MATRIX          Logical matrix name for labels/metadata
                        (default: ad-hoc)
  BENCH_RESULT_ID       Unique result id for labels/metadata
                        (default: result directory name)
  BENCH_CODE_GENERATION runtime for the candidate VCL API or legacy for a
                        frozen compile-time comparison build (default: runtime)
  BENCH_RUNTIME_SET_INTERNING
                        Candidate namespace mode: 0 for direct vectors or 1
                        for set interning (default: 0 outside decision rounds)
  BENCH_LEGACY_SET_INTERNING
                        Frozen legacy build mode. Required only with
                        BENCH_CODE_GENERATION=legacy.
  VMOD_BUILD_SRC        VMOD build-source checkout, independently mounted and
                        hashed from this measured-path harness (default: repo)
  XKEY_SRC              varnish-modules checkout for xkey baseline
                        (default: ../varnish-modules when present)
  RUN_XKEY              1 to build and run xkey baseline, 0 to skip,
                        auto to run when XKEY_SRC exists (default: auto)
  BENCH_BUILD_CFLAGS    Explicit common optimization/debug flags for the
                        cachetag and xkey VMODs (default: "-O2 -g")
  BENCH_BUILD_CPPFLAGS  Explicit common preprocessor flags for the cachetag
                        and xkey VMODs (default: empty)
  BENCH_BUILD_LDFLAGS   Explicit common linker flags for the cachetag and
                        xkey VMODs (default: empty)
  BENCH_VINYL_BUILD_PROFILE
                        optimized to configure Vinyl without
                        --enable-debugging-symbols and with
                        CFLAGS="-O2 -g -fno-omit-frame-pointer", or debug for
                        the historic --enable-debugging-symbols build, which
                        Vinyl's configure.ac turns into -O0 -g -fno-inline
                        (default: optimized). debug rows are not performance
                        evidence (benchmarks/rules/BR-027).
  RUN_NOINDEX           1 to run no-index load baseline, 0 to skip
                        (default: 1)
  BENCHMARK_CONTRACT    development-v1, comparison-v1, interning-screen-v1,
                        runtime-interning-decision-v1, or
                        persistent-purge-latency-screen-v1
                        (default: development-v1)
  OBJECTS               Objects to insert per workload (default: 1000)
  TAGS_PER_OBJECT       Tags attached in cachetag workload (default: 4)
  BENCH_PROFILE         explicit-purge, uniform-tags, zipfian-tags,
                        cms-entity-list, extreme-high-fanout,
                        low-fanout-unique, single-shared-tag,
                        single-unique-tag, ten-unique-tags,
                        five-unique-five-shared, cutover-mostly-unique,
                        cutover-mostly-shared, cutover-mixed,
                        mostly-unique-bound, mostly-shared-bound,
                        uniform-cyclic, hot-set, ordinary-body-4k,
                        cms-trace-static-v1, cms-trace-hot-set-v1,
                        xkey-contract,
                        short-ttl-high-churn,
                        bulk-purge-bursts, concurrent, purge-storm,
                        purged-cold-residency, populated-map-warm,
                        stream1-checkpoint-overlap,
                        phase6-fill-drain, eviction,
                        all, or a comma-separated profile list
                        (default: explicit-purge)
  BENCH_BUCKETS         Bucket cardinality for shared bucket tags
                        (default: 1024)
  BENCH_CLIENTS         Concurrent HTTP clients for Go driver load phases
                        (default: 1)
  BENCH_WARM_SECONDS    Timed post-load warm-hit phase duration for long-TTL
                        load profiles, 0 to disable (default: 5)
  BENCH_WARM_PASSES     Fixed complete cyclic warm passes. Required by the
                        runtime interning decision contract (default: 0)
  BENCH_WARM_CLIENT_SWEEP
                        Comma-separated, sequential resident-hit client sweep
                        after one prefill; requires unpaced warm traffic
                        (default: blank)
  BENCH_RESIDENT_HIT_DRIVER
                        go (default) or oha. oha is limited to the 100k-object
                        warm-client sweep and keeps Go prefill/residency checks.
  BENCH_OHA_WORKER_THREADS
                        Native oha worker threads for resident-hit sweeps
                        (default: BENCH_DRIVER_GOMAXPROCS)
  BENCH_FELLOW_VOLATILE_FALLBACK
                        1 to create duplicate persistent provider identities
                        and force deterministic volatile fallback (default: 0)
  BENCH_WARM_VALIDATE_HIT
                        Fail warm phase if any warm request is not a hit
                        (default: 1)
  BENCH_RESIDENCY_VALIDATE_OBJECTS
                        Maximum post-load residency probes, 0 means all
                        objects (default: 0)
  BENCH_HTTP_TIMEOUT    Per-request driver timeout in seconds (default: 30)
  BENCH_TAG_UNIVERSE    Tag universe for uniform/Zipfian profiles
                        (default: 10000)
  BENCH_TAG_LENGTH_CLASS
                        Tag text length class for cutover profiles: short,
                        default, or long (default: default)
  BENCH_VALIDATE_TAG_SHAPE
                        1 to fail the Go driver if sampled generated tags do
                        not match the requested tag count and cutover tag-length
                        class (default: 0)
  BENCH_PURGE_REQUESTS  Bulk purge requests per burst (default: 100)
  BENCH_BULK_PURGE_CONCURRENCY
                        Bulk purge worker count (default: 1; max: 8)
  BENCH_SKIP_PURGE      Generate only load plus shutdown for phased-purge
                        profiles; intended for shutdown probes (default: 0)
  BENCH_EXPECT_FELLOW_ATTR_BYTES_PER_OBJECT
                        Optional exact persistent Fellow singleton attribute
                        byte expectation for the Stream 6 load-only tripwire
  BENCH_PURGE_KEYS_PER_REQUEST
                        Keys per bulk purge request (default: 10)
  BENCH_PURGE_VALIDATE_OBJECTS
                        Object probes after an accepted cachetag purge
                        (default: 1000)
  BENCH_PURGE_SETTLE_MS
                        Optional delay before post-publication sanity probes
                        (default: 1000)
  BENCH_PURGE_VALIDATION_DELAY_MS
                        Legacy alias for BENCH_PURGE_SETTLE_MS when
                        BENCH_PURGE_SETTLE_MS is unset
  BENCH_PURGE_HIT_RECHECK_DELAY_MS
                        Delay before rechecking first post-settle stale-hit
                        probe
                        (default: 0)
  BENCH_ALLOW_STALE_AFTER_PURGE
                        Record stale-after-purge delivery windows instead of
                        failing the driver on stale hits (default: 0)
  BENCH_ALLOW_LRU_NUKED
                        Do not assert n_lru_nuked == 0 in generated VTCs for
                        over-resident shutdown/log-growth probes (default: 0)
  BENCH_PURGE_WINDOW_TIMEOUT_MS
                        Per-object timeout for post-purge fresh-generation
                        observation (default: 5000)
  BENCH_PURGE_WINDOW_CONCURRENCY
                        Worker concurrency for post-purge fresh-generation
                        probes, 0 for auto (default: 0)
  BENCH_CONCURRENT_SECONDS
                        Concurrent profile duration (default: 30)
  BENCH_CONCURRENT_READERS
                        Concurrent profile reader goroutines (default:
                        BENCH_CLIENTS)
  BENCH_CONCURRENT_WRITERS
                        Concurrent profile writer goroutines (default:
                        derived from BENCH_CLIENTS and insert ratio)
  BENCH_CONCURRENT_PURGERS
                        Concurrent profile purger goroutines (default: 1)
  BENCH_CONCURRENT_TARGET_RPS
                        Aggregate read/write offered RPS, 0 for unbounded
                        (default: 0)
  BENCH_CONCURRENT_PURGE_RATE
                        Concurrent profile purge requests/second (default: 5)
  BENCH_CONCURRENT_INSERT_EVERY
                        Insert every Nth concurrent request (default: 5)
  BENCH_PURGE_STORM_RATE
                        Purge-storm purge requests/second (default:
                        BENCH_CONCURRENT_PURGE_RATE)
  BENCH_PURGE_STORM_DISTINCT
                        Distinct purge keys used by purge-storm
                        (default: 100000)
  BENCH_PURGE_STORM_UNKNOWN_PERCENT
                        Percent of purge-storm keys absent from loaded objects
                        (default: 100)
  BENCH_PURGE_STORM_SOFT_PERCENT
                        Percent of purge-storm requests sent as soft purges
                        (default: 0)
  BENCH_POPULATED_MAP_ENTRIES
                        Unknown-tag purges preseeded before populated-map-warm
                        (default: 1000)
  BENCH_STREAM1_OVERLAP_PRESEED_ENTRIES
                        Exact distinct purges before the overlap trigger
                        (default: 100000)
  BENCH_STREAM1_OVERLAP_READS
                        Exact resident-hit reads released with the trigger
                        purge (default: 50000)
  BENCH_RESIDENCY_SWEEP_SECONDS
                        Seconds to sample object count after cold purge
                        (default: BENCH_CONCURRENT_SECONDS)
  BENCH_RESIDENCY_SAMPLE_MS
                        Object-count sample interval for cold residency
                        (default: 1000)
  BENCH_PHASE4_PRE_SECONDS
                        Read-hit window before the Phase 4 sweep (default: 5)
  BENCH_PHASE4_SWEEP_SECONDS
                        Read-hit window overlapping the Phase 4 purge/sweep
                        (default: 5)
  BENCH_PHASE4_POST_SECONDS
                        Read-hit window after the Phase 4 sweep (default: 5)
  BENCH_PHASE5_HOLD_MS  Phase 5 publication-window duration
                        (profile default)
  BENCH_PHASE5_CAP_PURGES
                        Distinct cap-pressure keys for phase5-held-cap
                        (profile default)
  BENCH_PHASE6_PRESSURE_BODY_BYTES
                        Body size used by the Phase 6 LRU-pressure cycle
                        (default: 4096)
  BENCH_PHASE6_QUIET_SECONDS
                        Quiet observation period after each Phase 6 cycle
                        (default: 6; minimum: 5)
  BENCH_MALLOC_CONF     jemalloc settings appended to vinyltest's existing
                        abort:true,junk:true defaults for benchmarked vinyld
  BENCH_MALLOC_ARENA_MAX
                        Optional glibc MALLOC_ARENA_MAX diagnostic fallback
  BENCH_MALLOC_TRIM_THRESHOLD
                        Optional glibc MALLOC_TRIM_THRESHOLD_ fallback
  BENCH_VALIDATE_RESIDENCY
                        Validate post-load cache residency with hit probes
                        (default: 1)
  BENCH_RESTART_TAG_PROFILE
                        Tag profile used by Fellow restart/demand-load shapes
                        (default: low-fanout-unique)
  BENCH_RESTART_TOUCH_PERCENT
                        Percent of object set first-touched after restart for
                        Fellow restart/demand-load shapes (default: 10)
  BENCH_EVICTION_STORAGE
                        Storage size for eviction profile VTCs (default: 1m)
  BENCH_COLD_RESIDENCY_STORAGE
                        Storage size for purged-cold-residency VTCs
                        (default: BENCH_STORAGE)
  BENCH_BACKEND_BODY_BYTES
                        Origin response body size for non-eviction profiles
                        (default: 2)
  BENCH_EVICTION_BODY_BYTES
                        Origin response body size for eviction profile
                        (default: 4096)
  BENCH_COLD_RESIDENCY_BODY_BYTES
                        Origin response body size for purged-cold-residency,
                        0 to use BENCH_BACKEND_BODY_BYTES (default: 0)
  BENCH_EVICTION_VALIDATE_OBJECTS
                        Eviction validation probe count (default: 1000)
  BENCH_SYSTEM_SAMPLE_INTERVAL
                        Seconds between host utilisation samples in .time
                        files, 0 to disable (default: 1.0)
  BENCH_DETAILED_MEMORY_INTERVAL
                        Seconds between isolated cache-process smaps/maps reads
                        (default: 1.0)
  BENCH_DETAILED_MEMORY_TIMEOUT
                        Seconds before killing a blocked process-detail helper
                        (default: 0.5)
  BENCH_STORAGE         Vinyl storage argument for generated workloads
                        (default: 256m)
  CACHE_TAG_BENCH_TTL   Override generated benchmark VCL TTL for selected
                        profiles (default: profile-specific)
  CACHE_TAG_CHURN_COMPACT_EACH_CYCLE
                        1 to compact after each rotating churn cycle
                        (default: enabled by deterministic incremental lane)
  BENCH_STORAGE_KIND    default for the normal benchmark storage path, fellow
                        for patched Slash/Fellow, buddy for Slash/Buddy, or
                        disk for Varnish's built-in disk stevedore
                        (default: default)
  BENCH_BUDDY_SIZE      Buddy storage size for BENCH_STORAGE_KIND=buddy
                        (default: BENCH_STORAGE)
  BENCH_BUDDY_RESERVE_CHUNKS
                        Buddy reserve_chunks tune value (default: 0)
  SLASH_SRC             Slash source checkout used with Slash-backed storage
                        (default: ../slash)
  BENCH_FELLOW_SIZE     Fellow storage file size (default: BENCH_STORAGE)
  BENCH_FELLOW_SEGMENT_SIZE
                        Fellow RAM-cache capacity, memsize (default: 1MB)
  BENCH_FELLOW_BLOCK_SIZE
                        Fellow expected object-size hint (default: 64KB)
  BENCH_CACHE_TAG_PERSIST
                        1 to persist cachetag metadata in generated cachetag
                        workloads, auto enables it for Fellow (default: auto)
  BENCH_CACHE_TAG_WAL_FSYNC
                        cachetag WAL fsync policy: strict or grouped
                        (default: strict)
  BENCH_CACHE_TAG_PURGE_HISTORY_MAX_ENTRIES
                        Override purge_history_max_entries in
                        generated cachetag namespaces (default: unset)
  BENCH_CACHE_TAG_SWEEP_INTERVAL
                        Override purge-map sweep_interval in generated
                        cachetag namespaces, for example 0s or 10s
                        (default: unset)
  BENCH_CACHE_TAG_SWEEP_BATCH_OBJECTS
                        Override sweep_batch_objects in generated cachetag
                        namespaces (default: VMOD default)
  BENCH_CACHE_TAG_SWEEP_BATCH_HOLD
                        Override sweep_batch_hold in generated cachetag
                        namespaces, for example 2ms or 0.002s
  BENCH_CACHE_TAG_SWEEP_BATCH_YIELD
                        Override sweep_batch_yield in generated cachetag
                        namespaces, for example 1ms or 0.001s
  BENCH_PURGEMAP_EXPECT_REBUILD
                        1 to assert purge-storm rebuilt the same-size purge map
                        rebuild and recovered empty slots (default: unset)
  BENCH_VINYL_THREAD_POOL_MAX
                        Maximum Vinyl worker threads in each pool for generated
                        workloads (default: 16). This is not a total-worker cap.
  BENCH_VINYL_THREAD_POOLS
                        Explicit Vinyl worker-pool count (default: 2). Hold both
                        worker settings fixed through a client sweep.
  BENCH_CPUSET_CPUS     Restrict the whole benchmark container to this CPU list.
  BENCH_DRIVER_CPUSET_CPUS
                        Restrict only the load driver with taskset -c.
  BENCH_BACKEND_CPUSET_CPUS
                        Restrict only the origin backend with taskset -c.
  BENCH_VINYL_CPUSET_CPUS
                        Restrict vinyltest and its Vinyl manager/cache children.
  BENCH_DRIVER_GOMAXPROCS, BENCH_BACKEND_GOMAXPROCS
                        Pin Go scheduler capacity (default: 1 for each helper).
  BENCH_DRIVER_GOGC, BENCH_BACKEND_GOGC
                        Pin Go GC percentage (default: 100).
  BENCH_DRIVER_GOMEMLIMIT, BENCH_BACKEND_GOMEMLIMIT
                        Pin Go memory limit (default: off).
  BENCH_DRIVER_HEADROOM_REQUIRED
                        1 requires an assigned driver CPU set and explicit
                        trivial-endpoint headroom declaration below (default: 0).
  BENCH_DRIVER_HEADROOM_TARGET_RPS
                        Target rate the measured lane must not exceed.
  BENCH_DRIVER_HEADROOM_PROVEN_RPS
                        Rate achieved by the driver against a trivial endpoint;
                        required to be at least 120% of TARGET_RPS when gated.
  CHURN_CYCLES          Load/sleep cycles for short-ttl-high-churn (default: 3)
  RUNS                  Repetitions per workload (default: 3)
  BENCH_WORKLOAD_FILTER Optional exact workload basename to run after generation;
                        a nonempty filter which matches nothing is an error
  BENCH_INTERN_LIFECYCLE_HEADER_BYTES
                        24 or 32 enables the deterministic intern lifecycle
                        workload with that byte-count oracle (default: 0/off).
                        Requires its exact filter and volatile runtime interning.
  SKIP_BUILD            1 to reuse BUILD_DIR after a successful build (default: 0).
                        Reuse is provenance-checked: the run fails if the cached
                        build's recorded source hashes no longer match the
                        mounted sources (benchmarks/rules/BR-016)
  VTC_LOG_BYTES         vinyltest internal log buffer size (default: 20M)
  VTC_TIMEOUT           vinyltest timeout in seconds (default: 300)
  VTC_QUIET             1 to pass -q to vinyltest, 0 to pass -v for full VTC logs
                        (default: 1)
  PERF_MODE             auto, off, or required for hardware counters
                        (default: auto)
  BENCH_PERF_RECORD     1/on/true to wrap selected vinyltest runs in
                        perf record, required to fail if perf is unavailable,
                        off/0 to disable (default: off)
  BENCH_PERF_RECORD_SCOPE
                        command to profile vinyltest and children, or system
                        to add perf record -a (default: command)
  BENCH_PERF_RECORD_PHASE
                        command to profile the full vinyltest command, or load
                        / warm / concurrent / warm_sweep_clients_N to profile
                        only that driver phase (default: command). With
                        BENCH_PERF_RECORD=required a phase whose marker never
                        appears fails the row instead of passing silently.
  BENCH_PERF_RECORD_TARGET
                        vinyld to profile only the cache process during a
                        phase profile, or descendants to profile the whole
                        vinyltest process tree (default: vinyld)
  BENCH_PERF_RECORD_CALL_GRAPH
                        fp or dwarf call-graph unwinder (default: fp)
  BENCH_PERF_RECORD_RUNS
                        Number of runs per workload to record, or all
                        (default: 1)
  BENCH_PERF_RECORD_WORKLOAD
                        Optional workload basename to profile while still
                        running the rest normally (default: empty)
  BENCH_PERF_FREQ       perf record frequency (default: 99)
  BENCH_PERF_STAT       1/on/true to count warm-phase events in the
                        vinyld process across the warm phase of the selected
                        runs, required to fail if perf cannot count, off/0 to
                        disable (default: off). Mutually exclusive with
                        BENCH_PERF_RECORD. The phase is always warm and the
                        target always vinyld.
  BENCH_PERF_STAT_RUNS  Number of runs per workload to count, or all. Judged
                        contracts require all (default: all)
  BENCH_PERF_STAT_WORKLOAD
                        Optional workload basename to count while still
                        running the rest normally (default: empty)
  BENCH_PERF_STAT_EVENTS
                        perf stat event list (default:
                        instructions,cycles,task-clock)
                        Writes /results/<workload>.run-<N>.warm.perf-stat.csv,
                        or a .warm.perf-stat.unavailable marker when no event
                        was counted
  BENCH_STALE_DELIVER   1 to emit the documented two-call shape, adding
                        if (tags.stale()) { return (restart); } to vcl_deliver
                        on the cachetag arm; 0 for the one-call shape with the
                        check in vcl_hit only (default: 0). This changes the
                        measured VCL, so it is part of the benchmark cohort
                        fingerprint (benchmarks/rules/BR-017)
EOF
}

case "${1:-}" in
	-h|--help)
		usage
		exit 0
		;;
esac

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
vmod_build_src=${VMOD_BUILD_SRC:-$repo_dir}
vmod_build_src=$(CDPATH= cd -- "$vmod_build_src" && pwd)
test -f "$vmod_build_src/bootstrap" || {
	echo "VMOD_BUILD_SRC is not a cachetag source checkout: $vmod_build_src" >&2
	exit 2
}
default_src="$repo_dir/../vinyl-cache"
vinyl_src=${1:-${VINYL_CACHE_SRC:-$default_src}}
vinyl_src=$(CDPATH= cd -- "$vinyl_src" && pwd)

image=${VINYL_DOCKER_IMAGE:-vinyl-cache-ubuntu-build}
docker_cmd=${DOCKER:-docker}
docker_run_args=${DOCKER_RUN_ARGS:-}
benchmark_dockerfile="$repo_dir/docker/vinyl-cache-ubuntu-build.Dockerfile"
test -f "$benchmark_dockerfile" || {
	echo "benchmark Dockerfile is missing: $benchmark_dockerfile" >&2
	exit 1
}
image_id=$($docker_cmd image inspect --format '{{.Id}}' "$image" 2>/dev/null) || {
	echo "benchmark image is unavailable locally: $image" >&2
	echo "Build or load the documented local image before running a benchmark." >&2
	exit 1
}
objects=${OBJECTS:-1000}
tags_per_object=${TAGS_PER_OBJECT:-4}
bench_profile=${BENCH_PROFILE:-explicit-purge}
bench_matrix=${BENCH_MATRIX:-ad-hoc}
bench_code_generation=${BENCH_CODE_GENERATION:-runtime}
bench_runtime_set_interning=${BENCH_RUNTIME_SET_INTERNING:-}
bench_legacy_set_interning=${BENCH_LEGACY_SET_INTERNING:-}
bench_buckets=${BENCH_BUCKETS:-1024}
bench_clients=${BENCH_CLIENTS:-1}
bench_warm_seconds=${BENCH_WARM_SECONDS:-5}
bench_warm_passes=${BENCH_WARM_PASSES:-0}
bench_warm_client_sweep=${BENCH_WARM_CLIENT_SWEEP:-}
bench_fellow_volatile_fallback=${BENCH_FELLOW_VOLATILE_FALLBACK:-0}
bench_warm_validate_hit=${BENCH_WARM_VALIDATE_HIT:-1}
bench_residency_validate_objects=${BENCH_RESIDENCY_VALIDATE_OBJECTS:-0}
bench_http_timeout=${BENCH_HTTP_TIMEOUT:-30}
bench_tag_universe=${BENCH_TAG_UNIVERSE:-10000}
bench_hot_set_objects=${BENCH_HOT_SET_OBJECTS:-0}
bench_tag_length_class=${BENCH_TAG_LENGTH_CLASS:-default}
bench_validate_tag_shape=${BENCH_VALIDATE_TAG_SHAPE:-0}
bench_purge_requests=${BENCH_PURGE_REQUESTS:-100}
bench_bulk_purge_concurrency=${BENCH_BULK_PURGE_CONCURRENCY:-1}
bench_purge_latency_expected_wal_records_per_header=${BENCH_PURGE_LATENCY_EXPECTED_WAL_RECORDS_PER_HEADER:-}
bench_skip_purge=${BENCH_SKIP_PURGE:-0}
bench_expect_fellow_attr_bytes_per_object=${BENCH_EXPECT_FELLOW_ATTR_BYTES_PER_OBJECT:-}
bench_purge_keys_per_request=${BENCH_PURGE_KEYS_PER_REQUEST:-10}
bench_purge_validate_objects=${BENCH_PURGE_VALIDATE_OBJECTS:-1000}
bench_purge_settle_ms=${BENCH_PURGE_SETTLE_MS:-${BENCH_PURGE_VALIDATION_DELAY_MS:-1000}}
bench_purge_validation_delay_ms=${BENCH_PURGE_VALIDATION_DELAY_MS:-}
bench_purge_hit_recheck_delay_ms=${BENCH_PURGE_HIT_RECHECK_DELAY_MS:-0}
bench_allow_stale_after_purge=${BENCH_ALLOW_STALE_AFTER_PURGE:-0}
bench_allow_lru_nuked=${BENCH_ALLOW_LRU_NUKED:-0}
bench_purge_window_timeout_ms=${BENCH_PURGE_WINDOW_TIMEOUT_MS:-5000}
bench_purge_window_concurrency=${BENCH_PURGE_WINDOW_CONCURRENCY:-0}
bench_concurrent_seconds=${BENCH_CONCURRENT_SECONDS:-30}
bench_concurrent_readers=${BENCH_CONCURRENT_READERS:-$bench_clients}
bench_concurrent_writers=${BENCH_CONCURRENT_WRITERS:-}
bench_concurrent_purgers=${BENCH_CONCURRENT_PURGERS:-1}
bench_concurrent_target_rps=${BENCH_CONCURRENT_TARGET_RPS:-0}
bench_concurrent_purge_rate=${BENCH_CONCURRENT_PURGE_RATE:-5}
bench_concurrent_insert_every=${BENCH_CONCURRENT_INSERT_EVERY:-5}
bench_purge_storm_rate=${BENCH_PURGE_STORM_RATE:-$bench_concurrent_purge_rate}
bench_purge_storm_distinct=${BENCH_PURGE_STORM_DISTINCT:-100000}
bench_purge_storm_unknown_percent=${BENCH_PURGE_STORM_UNKNOWN_PERCENT:-100}
bench_purge_storm_soft_percent=${BENCH_PURGE_STORM_SOFT_PERCENT:-0}
bench_populated_map_entries=${BENCH_POPULATED_MAP_ENTRIES:-1000}
bench_stream1_overlap_preseed_entries=${BENCH_STREAM1_OVERLAP_PRESEED_ENTRIES:-100000}
bench_stream1_overlap_reads=${BENCH_STREAM1_OVERLAP_READS:-50000}
bench_residency_sweep_seconds=${BENCH_RESIDENCY_SWEEP_SECONDS:-$bench_concurrent_seconds}
bench_residency_sample_ms=${BENCH_RESIDENCY_SAMPLE_MS:-1000}
bench_phase4_pre_seconds=${BENCH_PHASE4_PRE_SECONDS:-5}
bench_phase4_sweep_seconds=${BENCH_PHASE4_SWEEP_SECONDS:-5}
bench_phase4_post_seconds=${BENCH_PHASE4_POST_SECONDS:-5}
bench_phase4_attribution_guard_ms=${BENCH_PHASE4_ATTRIBUTION_GUARD_MS:-10}
bench_phase5_hold_ms=${BENCH_PHASE5_HOLD_MS:-}
bench_phase5_cap_purges=${BENCH_PHASE5_CAP_PURGES:-}
bench_phase6_pressure_body_bytes=${BENCH_PHASE6_PRESSURE_BODY_BYTES:-4096}
bench_phase6_quiet_seconds=${BENCH_PHASE6_QUIET_SECONDS:-6}
bench_malloc_conf=${BENCH_MALLOC_CONF:-}
bench_malloc_arena_max=${BENCH_MALLOC_ARENA_MAX:-}
bench_malloc_trim_threshold=${BENCH_MALLOC_TRIM_THRESHOLD_:-${BENCH_MALLOC_TRIM_THRESHOLD:-}}
bench_instrument_obj_mtx=${BENCH_INSTRUMENT_OBJ_MTX:-0}
bench_validate_residency=${BENCH_VALIDATE_RESIDENCY:-1}
bench_restart_tag_profile=${BENCH_RESTART_TAG_PROFILE:-low-fanout-unique}
bench_restart_touch_percent=${BENCH_RESTART_TOUCH_PERCENT:-10}
bench_eviction_storage=${BENCH_EVICTION_STORAGE:-1m}
bench_backend_body_bytes=${BENCH_BACKEND_BODY_BYTES:-2}
bench_eviction_body_bytes=${BENCH_EVICTION_BODY_BYTES:-4096}
bench_cold_residency_body_bytes=${BENCH_COLD_RESIDENCY_BODY_BYTES:-0}
bench_eviction_validate_objects=${BENCH_EVICTION_VALIDATE_OBJECTS:-1000}
bench_http_disable_keepalives=${BENCH_HTTP_DISABLE_KEEPALIVES:-}
bench_system_sample_interval=${BENCH_SYSTEM_SAMPLE_INTERVAL:-1.0}
bench_detailed_memory_interval=${BENCH_DETAILED_MEMORY_INTERVAL:-1.0}
bench_detailed_memory_timeout=${BENCH_DETAILED_MEMORY_TIMEOUT:-0.5}
bench_storage=${BENCH_STORAGE:-256m}
bench_cold_residency_storage=${BENCH_COLD_RESIDENCY_STORAGE:-$bench_storage}
cache_tag_bench_ttl=${CACHE_TAG_BENCH_TTL:-}
cache_tag_churn_compact_each_cycle=${CACHE_TAG_CHURN_COMPACT_EACH_CYCLE:-0}
bench_storage_kind=${BENCH_STORAGE_KIND:-default}
bench_fellow_size=${BENCH_FELLOW_SIZE:-$bench_storage}
bench_fellow_segment_size=${BENCH_FELLOW_SEGMENT_SIZE:-1MB}
bench_fellow_block_size=${BENCH_FELLOW_BLOCK_SIZE:-64KB}
bench_buddy_size=${BENCH_BUDDY_SIZE:-$bench_storage}
bench_buddy_reserve_chunks=${BENCH_BUDDY_RESERVE_CHUNKS:-0}
bench_timeout_idle=${BENCH_TIMEOUT_IDLE:-}
bench_backend_idle_timeout=${BENCH_BACKEND_IDLE_TIMEOUT:-}
bench_cache_tag_persist=${BENCH_CACHE_TAG_PERSIST:-auto}
bench_cache_tag_wal_fsync=${BENCH_CACHE_TAG_WAL_FSYNC:-strict}
bench_cache_tag_purge_history_max_entries=${BENCH_CACHE_TAG_PURGE_HISTORY_MAX_ENTRIES:-}
bench_stream1_expect_checkpoint=${BENCH_STREAM1_EXPECT_CHECKPOINT:-}
bench_cache_tag_sweep_interval=${BENCH_CACHE_TAG_SWEEP_INTERVAL:-}
bench_cache_tag_vsc_publish_interval=${BENCH_CACHE_TAG_VSC_PUBLISH_INTERVAL:-}
bench_cache_tag_sweep_batch_objects=${BENCH_CACHE_TAG_SWEEP_BATCH_OBJECTS:-}
bench_cache_tag_sweep_batch_hold=${BENCH_CACHE_TAG_SWEEP_BATCH_HOLD:-}
bench_cache_tag_sweep_batch_yield=${BENCH_CACHE_TAG_SWEEP_BATCH_YIELD:-}
if [ -z "$bench_cache_tag_sweep_interval" ] &&
	case ",$bench_profile," in
		*,fellow-restart-hot-purge,*) true ;;
		*) false ;;
	esac
then
	bench_cache_tag_sweep_interval=0s
fi
bench_purgemap_expect_rebuild=${BENCH_PURGEMAP_EXPECT_REBUILD:-}
bench_shutdown_drain_seconds=${BENCH_SHUTDOWN_DRAIN_SECONDS:-}
bench_vinyl_thread_pool_max=${BENCH_VINYL_THREAD_POOL_MAX:-16}
bench_vinyl_thread_pools=${BENCH_VINYL_THREAD_POOLS:-2}
bench_cpuset_cpus=${BENCH_CPUSET_CPUS:-}
bench_driver_cpuset_cpus=${BENCH_DRIVER_CPUSET_CPUS:-}
bench_backend_cpuset_cpus=${BENCH_BACKEND_CPUSET_CPUS:-}
bench_vinyl_cpuset_cpus=${BENCH_VINYL_CPUSET_CPUS:-}
bench_driver_gomaxprocs=${BENCH_DRIVER_GOMAXPROCS:-1}
bench_backend_gomaxprocs=${BENCH_BACKEND_GOMAXPROCS:-1}
bench_driver_gogc=${BENCH_DRIVER_GOGC:-100}
bench_backend_gogc=${BENCH_BACKEND_GOGC:-100}
bench_driver_gomemlimit=${BENCH_DRIVER_GOMEMLIMIT:-off}
bench_backend_gomemlimit=${BENCH_BACKEND_GOMEMLIMIT:-off}
bench_resident_hit_driver=${BENCH_RESIDENT_HIT_DRIVER:-go}
bench_oha_worker_threads=${BENCH_OHA_WORKER_THREADS:-$bench_driver_gomaxprocs}
benchmark_contract=${BENCHMARK_CONTRACT:-development-v1}
case "$benchmark_contract" in
	persistent-purge-latency-screen-v1:1)
		benchmark_contract=persistent-purge-latency-screen-v1
		bench_purge_latency_expected_wal_records_per_header=1
		;;
	persistent-purge-latency-screen-v1:10)
		benchmark_contract=persistent-purge-latency-screen-v1
		bench_purge_latency_expected_wal_records_per_header=10
		;;
esac
bench_runtime_interning_decision=0
if [ "$benchmark_contract" = runtime-interning-decision-v1 ]; then
	bench_runtime_interning_decision=1
	[ -n "$bench_cache_tag_sweep_interval" ] || bench_cache_tag_sweep_interval=0s
	[ -n "$bench_cache_tag_vsc_publish_interval" ] || bench_cache_tag_vsc_publish_interval=1h
fi
xkey_src=${XKEY_SRC:-"$repo_dir/../varnish-modules"}
run_xkey=${RUN_XKEY:-auto}
if [ "$run_xkey" = auto ]; then
	if [ -d "$xkey_src/src" ]; then
		run_xkey=1
	else
		run_xkey=0
	fi
fi
if [ -n "${RUN_NOINDEX+x}" ]; then
	run_noindex=$RUN_NOINDEX
else
	case ",$bench_profile," in
		*,phase6-fill-drain,*) run_noindex=0 ;;
		*) run_noindex=1 ;;
	esac
fi
bench_fixture_manifest=${BENCH_FIXTURE_MANIFEST:-/cachetag-host/benchmarks/fixtures/cms-trace-static-v1.manifest.json}
bench_comparison_memory_endpoints=${BENCH_COMPARISON_MEMORY_ENDPOINTS:-0}
bench_memory_post_load_quiet_seconds=${BENCH_MEMORY_POST_LOAD_QUIET_SECONDS:-30}
bench_memory_confirmation_quiet_seconds=${BENCH_MEMORY_CONFIRMATION_QUIET_SECONDS:-10}
case "$benchmark_contract" in
	comparison-v1|interning-screen-v1|runtime-interning-decision-v1|persistent-purge-latency-screen-v1) build_provenance_mode=strict ;;
	development-v1) build_provenance_mode=development ;;
	*) echo "BENCHMARK_CONTRACT must be comparison-v1, interning-screen-v1, runtime-interning-decision-v1, persistent-purge-latency-screen-v1, or development-v1" >&2; exit 2 ;;
esac
if [ "$benchmark_contract" = persistent-purge-latency-screen-v1 ]; then
	[ "$bench_profile" = bulk-purge-bursts ] || { echo "persistent-purge-latency-screen-v1 requires BENCH_PROFILE=bulk-purge-bursts" >&2; exit 2; }
	[ "$objects" = 10000 ] && [ "$bench_buckets" = 64 ] && [ "$bench_purge_requests" = 100 ] && [ "$bench_purge_keys_per_request" = 10 ] || { echo "persistent-purge-latency-screen-v1 requires fixed 10k/64/100x10 work" >&2; exit 2; }
	[ "$bench_storage_kind" = fellow ] && [ "$bench_cache_tag_persist" = 1 ] && [ "$bench_cache_tag_wal_fsync" = strict ] || { echo "persistent-purge-latency-screen-v1 requires persistent Fellow strict WAL" >&2; exit 2; }
	[ "$run_xkey" = 0 ] && [ "$run_noindex" = 0 ] && [ "$bench_runtime_set_interning" = 0 ] || { echo "persistent-purge-latency-screen-v1 requires cachetag direct mode only" >&2; exit 2; }
	case "$bench_purge_latency_expected_wal_records_per_header" in 1|10) ;; *) echo "persistent-purge-latency-screen-v1 requires BENCH_PURGE_LATENCY_EXPECTED_WAL_RECORDS_PER_HEADER=1 or 10" >&2; exit 2 ;; esac
fi
case "$bench_code_generation" in
	runtime)
		[ -z "$bench_legacy_set_interning" ] || { echo "BENCH_LEGACY_SET_INTERNING is invalid for runtime generation" >&2; exit 2; }
		if [ -z "$bench_runtime_set_interning" ]; then
			if [ "$benchmark_contract" = runtime-interning-decision-v1 ]; then
				echo "runtime-interning-decision-v1 requires BENCH_RUNTIME_SET_INTERNING=0 or 1" >&2
				exit 2
			fi
			bench_runtime_set_interning=0
		fi
		case "$bench_runtime_set_interning" in 0|1) ;; *) echo "BENCH_RUNTIME_SET_INTERNING must be 0 or 1" >&2; exit 2 ;; esac
		;;
	legacy)
		[ -z "$bench_runtime_set_interning" ] || { echo "BENCH_RUNTIME_SET_INTERNING is invalid for legacy generation" >&2; exit 2; }
		case "$bench_legacy_set_interning" in 0|1) ;; *) echo "BENCH_LEGACY_SET_INTERNING must be 0 or 1 for legacy generation" >&2; exit 2 ;; esac
		;;
	*) echo "BENCH_CODE_GENERATION must be legacy or runtime" >&2; exit 2 ;;
esac
case "$bench_fellow_volatile_fallback" in
	0|1) ;;
	*) echo "BENCH_FELLOW_VOLATILE_FALLBACK must be 0 or 1" >&2; exit 2 ;;
esac
for cpu_list in "$bench_cpuset_cpus" "$bench_driver_cpuset_cpus" "$bench_backend_cpuset_cpus" "$bench_vinyl_cpuset_cpus"; do
	case "$cpu_list" in *[!0-9,-]*) echo "CPU lists may contain only digits, commas and hyphens" >&2; exit 2 ;; esac
done
case "$bench_driver_gomaxprocs:$bench_backend_gomaxprocs:$bench_driver_gogc:$bench_backend_gogc" in
	*[!0-9:]*) echo "GOMAXPROCS and GOGC controls must be non-negative integers" >&2; exit 2 ;;
esac
case "$bench_resident_hit_driver" in
	go|oha) ;;
	*) echo "BENCH_RESIDENT_HIT_DRIVER must be go or oha" >&2; exit 2 ;;
esac
case "$bench_oha_worker_threads" in
	''|*[!0-9]*|0) echo "BENCH_OHA_WORKER_THREADS must be a positive integer" >&2; exit 2 ;;
esac
if [ "$bench_resident_hit_driver" = oha ]; then
	[ "$objects" = 100000 ] || { echo "BENCH_RESIDENT_HIT_DRIVER=oha requires OBJECTS=100000" >&2; exit 2; }
	[ -n "$bench_warm_client_sweep" ] || { echo "BENCH_RESIDENT_HIT_DRIVER=oha requires BENCH_WARM_CLIENT_SWEEP" >&2; exit 2; }
	[ "$bench_warm_validate_hit" = 1 ] || { echo "BENCH_RESIDENT_HIT_DRIVER=oha requires BENCH_WARM_VALIDATE_HIT=1" >&2; exit 2; }
	[ "$bench_validate_residency" = 1 ] && [ "$bench_residency_validate_objects" = 0 ] || { echo "BENCH_RESIDENT_HIT_DRIVER=oha requires full Go residency validation" >&2; exit 2; }
fi
bench_driver_headroom_required=${BENCH_DRIVER_HEADROOM_REQUIRED:-0}
bench_driver_headroom_target_rps=${BENCH_DRIVER_HEADROOM_TARGET_RPS:-}
bench_driver_headroom_proven_rps=${BENCH_DRIVER_HEADROOM_PROVEN_RPS:-}
bench_driver_headroom_seconds=${BENCH_DRIVER_HEADROOM_SECONDS:-3}
case "$bench_vinyl_thread_pool_max:$bench_vinyl_thread_pools" in
	*[!0-9:]*|0:*|*:0)
		echo "BENCH_VINYL_THREAD_POOL_MAX and BENCH_VINYL_THREAD_POOLS must be positive integers" >&2
		exit 2
		;;
esac
case "$bench_driver_headroom_required" in
	0|1) ;;
	*) echo "BENCH_DRIVER_HEADROOM_REQUIRED must be 0 or 1" >&2; exit 2 ;;
esac
if [ "$bench_driver_headroom_required" = 1 ]; then
	case "$bench_driver_headroom_target_rps:$bench_driver_headroom_seconds" in
		*[!0-9:]*|0:*|*:0)
			echo "driver headroom gate requires positive integer TARGET_RPS and duration" >&2
			exit 2
			;;
	esac
	if [ -z "$bench_driver_cpuset_cpus" ]; then
		echo "driver headroom gate requires BENCH_DRIVER_CPUSET_CPUS" >&2
		exit 2
	fi
fi
if [ "$benchmark_contract" = comparison-v1 ] || [ "$benchmark_contract" = interning-screen-v1 ]; then
	[ "$bench_comparison_memory_endpoints" = 1 ] || { echo "$benchmark_contract requires BENCH_COMPARISON_MEMORY_ENDPOINTS=1" >&2; exit 2; }
	[ "$bench_driver_headroom_required" = 1 ] || { echo "$benchmark_contract requires executable driver headroom" >&2; exit 2; }
	case "$bench_concurrent_target_rps:$bench_warm_seconds" in
		*[!0-9:]*|0:*|*:0) echo "$benchmark_contract requires positive offered-rate and warm-duration values" >&2; exit 2 ;;
	esac
	[ "$bench_concurrent_target_rps" = "$bench_driver_headroom_target_rps" ] || {
		echo "$benchmark_contract requires BENCH_CONCURRENT_TARGET_RPS to match the headroom target" >&2; exit 2;
	}
	[ -n "$bench_vinyl_cpuset_cpus" ] && [ -n "$bench_driver_cpuset_cpus" ] && [ -n "$bench_backend_cpuset_cpus" ] || {
		echo "$benchmark_contract requires explicit Vinyl, driver and backend CPU sets" >&2; exit 2;
	}
	if [ "$benchmark_contract" = comparison-v1 ]; then
		[ "$run_xkey" = 1 ] || { echo "comparison-v1 requires RUN_XKEY=1" >&2; exit 2; }
	else
		[ "$run_xkey" = 0 ] || { echo "interning-screen-v1 requires RUN_XKEY=0" >&2; exit 2; }
		[ "$run_noindex" = 0 ] || { echo "interning-screen-v1 requires RUN_NOINDEX=0" >&2; exit 2; }
	fi
fi
churn_cycles_default=3
case ",$bench_profile," in
	*,phase6-fill-drain,*) churn_cycles_default=10 ;;
esac
churn_cycles=${CHURN_CYCLES:-$churn_cycles_default}
runs=${RUNS:-3}
bench_workload_filter=${BENCH_WORKLOAD_FILTER:-}
bench_intern_lifecycle_header_bytes=${BENCH_INTERN_LIFECYCLE_HEADER_BYTES:-0}
case "$bench_intern_lifecycle_header_bytes" in
	0|24|32) ;;
	*) echo "BENCH_INTERN_LIFECYCLE_HEADER_BYTES must be 0, 24, or 32" >&2; exit 2 ;;
esac
skip_build=${SKIP_BUILD:-0}
vtc_log_bytes=${VTC_LOG_BYTES:-20M}
vtc_timeout=${VTC_TIMEOUT:-300}
vtc_quiet=${VTC_QUIET:-1}
perf_mode=${PERF_MODE:-auto}
bench_perf_record=${BENCH_PERF_RECORD:-off}
bench_perf_record_scope=${BENCH_PERF_RECORD_SCOPE:-command}
bench_perf_record_phase=${BENCH_PERF_RECORD_PHASE:-command}
bench_perf_record_target=${BENCH_PERF_RECORD_TARGET:-vinyld}
bench_perf_record_call_graph=${BENCH_PERF_RECORD_CALL_GRAPH:-fp}
bench_perf_record_runs=${BENCH_PERF_RECORD_RUNS:-1}
bench_perf_record_workload=${BENCH_PERF_RECORD_WORKLOAD:-}
bench_perf_freq=${BENCH_PERF_FREQ:-99}
bench_perf_stat=${BENCH_PERF_STAT:-off}
bench_perf_stat_runs=${BENCH_PERF_STAT_RUNS:-all}
bench_perf_stat_workload=${BENCH_PERF_STAT_WORKLOAD:-}
bench_perf_stat_events=${BENCH_PERF_STAT_EVENTS:-instructions,cycles,task-clock}
bench_stale_deliver=${BENCH_STALE_DELIVER:-0}
bench_build_cflags=${BENCH_BUILD_CFLAGS:--O2 -g}
bench_build_cppflags=${BENCH_BUILD_CPPFLAGS:-}
bench_build_ldflags=${BENCH_BUILD_LDFLAGS:-}
bench_vinyl_build_profile=${BENCH_VINYL_BUILD_PROFILE:-optimized}
case "$bench_vinyl_build_profile" in
	optimized|debug) ;;
	*)
		echo "unknown BENCH_VINYL_BUILD_PROFILE=$bench_vinyl_build_profile (optimized or debug)" >&2
		exit 2
		;;
esac
if [ "$run_xkey" = 1 ]; then
	xkey_src=$(CDPATH= cd -- "$xkey_src" && pwd)
else
	xkey_src=$repo_dir
fi
case "$run_noindex" in
	0|1) ;;
	*)
		echo "RUN_NOINDEX must be 0 or 1" >&2
		exit 2
		;;
esac
if [ -z "$bench_shutdown_drain_seconds" ]; then
	if [ "$bench_storage_kind" = fellow ]; then
		bench_shutdown_drain_seconds=2
	else
		bench_shutdown_drain_seconds=0
	fi
fi
if [ -z "$bench_timeout_idle" ]; then
	if [ "$bench_storage_kind" = fellow ]; then
		bench_timeout_idle=1
	else
		bench_timeout_idle=
	fi
fi
if [ -z "$bench_backend_idle_timeout" ]; then
	if [ "$bench_storage_kind" = fellow ]; then
		bench_backend_idle_timeout=1
	else
		bench_backend_idle_timeout=
	fi
fi
if [ -z "$bench_http_disable_keepalives" ]; then
	bench_http_disable_keepalives=0
fi

case "$bench_storage_kind" in
	default|fellow|buddy|disk) ;;
	*)
		echo "BENCH_STORAGE_KIND must be default, fellow, buddy, or disk" >&2
		exit 2
		;;
esac
case "$bench_malloc_conf" in
	*[!A-Za-z0-9_:,.-]*)
		echo "BENCH_MALLOC_CONF contains unsupported characters" >&2
		exit 2
		;;
esac
case "$bench_malloc_arena_max:$bench_malloc_trim_threshold" in
	*[!0-9:-]*)
		echo "allocator fallback knobs must be integers" >&2
		exit 2
		;;
esac
case "$bench_buddy_reserve_chunks" in
	""|*[!0-9]*)
		echo "BENCH_BUDDY_RESERVE_CHUNKS must be a non-negative integer" >&2
		exit 2
		;;
esac
case "$bench_hot_set_objects" in
	''|*[!0-9]*) echo "BENCH_HOT_SET_OBJECTS must be a non-negative integer" >&2; exit 2 ;;
esac
case "$bench_stale_deliver" in
	0|1) ;;
	*) echo "BENCH_STALE_DELIVER must be 0 or 1" >&2; exit 2 ;;
esac
case "$bench_perf_stat" in
	0|off|no|false|1|yes|true|on|required) ;;
	*) echo "BENCH_PERF_STAT must be 0/off or 1/on or required" >&2; exit 2 ;;
esac
case "$bench_perf_stat_runs" in
	all) ;;
	""|0|*[!0-9]*) echo "BENCH_PERF_STAT_RUNS must be all or a positive integer" >&2; exit 2 ;;
	*) ;;
esac
[ -n "$bench_perf_stat_events" ] || { echo "BENCH_PERF_STAT_EVENTS must not be empty" >&2; exit 2; }
case "$bench_warm_passes" in
	''|*[!0-9]*) echo "BENCH_WARM_PASSES must be a non-negative integer" >&2; exit 2 ;;
esac
if [ "$benchmark_contract" = runtime-interning-decision-v1 ]; then
	[ "$objects" = 1000000 ] || { echo "runtime-interning-decision-v1 requires OBJECTS=1000000" >&2; exit 2; }
	[ "$tags_per_object" = 5 ] || { echo "runtime-interning-decision-v1 requires TAGS_PER_OBJECT=5" >&2; exit 2; }
	[ "$bench_profile" = "interning-shared-five,interning-unique-five" ] || { echo "runtime-interning-decision-v1 requires the frozen shared/unique profile pair" >&2; exit 2; }
	[ "$bench_storage_kind" = default ] || { echo "runtime-interning-decision-v1 requires Default storage" >&2; exit 2; }
	[ "$run_xkey" = 0 ] && [ "$run_noindex" = 0 ] || { echo "runtime-interning-decision-v1 excludes xkey and noindex" >&2; exit 2; }
	[ "$runs" = 3 ] || { echo "runtime-interning-decision-v1 requires RUNS=3" >&2; exit 2; }
	[ "$bench_warm_passes" -gt 0 ] || { echo "runtime-interning-decision-v1 requires positive BENCH_WARM_PASSES" >&2; exit 2; }
	[ "$bench_residency_validate_objects" = 0 ] || { echo "runtime-interning-decision-v1 requires full residency validation" >&2; exit 2; }
	[ "$bench_perf_stat" = required ] || { echo "runtime-interning-decision-v1 requires BENCH_PERF_STAT=required" >&2; exit 2; }
	[ "$bench_perf_stat_runs" = all ] || { echo "runtime-interning-decision-v1 requires BENCH_PERF_STAT_RUNS=all" >&2; exit 2; }
	case ",$bench_perf_stat_events," in *,instructions,*) ;; *) echo "runtime-interning-decision-v1 requires the instructions event" >&2; exit 2 ;; esac
	[ "$bench_validate_residency" = 1 ] || { echo "runtime-interning-decision-v1 requires residency validation" >&2; exit 2; }
	[ "$bench_skip_purge" = 1 ] || { echo "runtime-interning-decision-v1 requires BENCH_SKIP_PURGE=1" >&2; exit 2; }
	[ "$bench_driver_headroom_required" = 1 ] || { echo "runtime-interning-decision-v1 requires executable driver headroom" >&2; exit 2; }
	[ -n "$bench_vinyl_cpuset_cpus" ] && [ -n "$bench_driver_cpuset_cpus" ] && [ -n "$bench_backend_cpuset_cpus" ] || {
		echo "runtime-interning-decision-v1 requires explicit Vinyl, driver, and backend CPU sets" >&2
		exit 2
	}
fi
case "$benchmark_contract:$bench_perf_stat" in
	comparison-v1:1|comparison-v1:yes|comparison-v1:true|comparison-v1:on|comparison-v1:required|interning-screen-v1:1|interning-screen-v1:yes|interning-screen-v1:true|interning-screen-v1:on|interning-screen-v1:required|runtime-interning-decision-v1:required)
		[ "$bench_perf_stat_runs" = all ] || { echo "$benchmark_contract requires BENCH_PERF_STAT_RUNS=all" >&2; exit 2; }
		;;
esac
# Both wrappers own the same vinyltest invocation and would attach two
# profilers to one vinyld. Refuse rather than silently dropping one.
case "$bench_perf_record:$bench_perf_stat" in
	1:*|yes:*|true:*|on:*|required:*)
		case "$bench_perf_stat" in
			1|yes|true|on|required)
				echo "BENCH_PERF_RECORD and BENCH_PERF_STAT are mutually exclusive" >&2
				exit 2
				;;
		esac
		;;
esac
case "$vtc_quiet" in
	0|1) ;;
	*)
		echo "VTC_QUIET must be 0 or 1" >&2
		exit 2
		;;
esac
case "$bench_cache_tag_wal_fsync" in
	strict|grouped) ;;
	*)
		echo "BENCH_CACHE_TAG_WAL_FSYNC must be strict or grouped" >&2
		exit 2
		;;
esac
case "$bench_tag_length_class" in
	short|default|long) ;;
	*)
		echo "BENCH_TAG_LENGTH_CLASS must be short, default, or long" >&2
		exit 2
		;;
esac
case "$bench_validate_tag_shape" in
	0|1|true|false|yes|no|on|off) ;;
	*)
		echo "BENCH_VALIDATE_TAG_SHAPE must be boolean" >&2
		exit 2
		;;
esac
case "$bench_expect_fellow_attr_bytes_per_object" in
	""|*[!0-9]*)
		if [ -n "$bench_expect_fellow_attr_bytes_per_object" ]; then
			echo "BENCH_EXPECT_FELLOW_ATTR_BYTES_PER_OBJECT must be a positive integer" >&2
			exit 2
		fi
		;;
	0)
		echo "BENCH_EXPECT_FELLOW_ATTR_BYTES_PER_OBJECT must be a positive integer" >&2
		exit 2
		;;
esac
case "$bench_cache_tag_purge_history_max_entries" in
	""|*[!0-9]*)
		if [ -n "$bench_cache_tag_purge_history_max_entries" ]; then
			echo "BENCH_CACHE_TAG_PURGE_HISTORY_MAX_ENTRIES must be a non-negative integer" >&2
			exit 2
		fi
		;;
esac
case "$bench_stream1_expect_checkpoint" in
	""|initial-only|retained) ;;
	*)
		echo "BENCH_STREAM1_EXPECT_CHECKPOINT must be initial-only, retained, or unset" >&2
		exit 2
		;;
esac
case "$bench_stream1_overlap_preseed_entries:$bench_stream1_overlap_reads" in
	*[!0-9:]*|0:*|*:0)
		echo "BENCH_STREAM1_OVERLAP_PRESEED_ENTRIES and BENCH_STREAM1_OVERLAP_READS must be positive integers" >&2
		exit 2
		;;
esac
case "$bench_cache_tag_sweep_batch_objects" in
	""|*[!0-9]*)
		if [ -n "$bench_cache_tag_sweep_batch_objects" ]; then
			echo "BENCH_CACHE_TAG_SWEEP_BATCH_OBJECTS must be a positive integer" >&2
			exit 2
		fi
		;;
	0)
		echo "BENCH_CACHE_TAG_SWEEP_BATCH_OBJECTS must be a positive integer" >&2
		exit 2
		;;
esac
case "$bench_purgemap_expect_rebuild" in
	""|0|1|true|false|yes|no|on|off) ;;
	*)
		echo "BENCH_PURGEMAP_EXPECT_REBUILD must be boolean-like" >&2
		exit 2
		;;
esac
case "$cache_tag_churn_compact_each_cycle" in
	0|1) ;;
	*)
		echo "CACHE_TAG_CHURN_COMPACT_EACH_CYCLE must be 0 or 1" >&2
		exit 2
		;;
esac
if [ "$bench_cache_tag_persist" = auto ]; then
	if [ "$bench_storage_kind" = fellow ]; then
		bench_cache_tag_persist=1
	else
		bench_cache_tag_persist=0
	fi
fi
case "$bench_cache_tag_persist" in
	0|1) ;;
	*)
		echo "BENCH_CACHE_TAG_PERSIST must be auto, 0, or 1" >&2
		exit 2
		;;
esac
if [ "$bench_intern_lifecycle_header_bytes" != 0 ]; then
	[ "$bench_storage_kind" = default ] && [ "$bench_cache_tag_persist" = 0 ] &&
		[ "$bench_code_generation" = runtime ] && [ "$bench_runtime_set_interning" = 1 ] &&
		[ "$run_xkey" = 0 ] && [ "$run_noindex" = 0 ] &&
		[ "$bench_workload_filter" = cachetag_intern_lifecycle ] || {
		echo "intern lifecycle requires volatile Default runtime interning, cachetag only, and its exact workload filter" >&2
		exit 2
	}
fi
slash_mount_args=
fellow_io_uring_security_opt=none
if [ "$bench_storage_kind" = fellow ] || [ "$bench_storage_kind" = buddy ]; then
	default_slash_src="$repo_dir/../slash"
	slash_src=${SLASH_SRC:-$default_slash_src}
	slash_src=$(CDPATH= cd -- "$slash_src" && pwd)
	case "$slash_src" in
		*[[:space:]]*)
			echo "SLASH_SRC path must not contain whitespace: $slash_src" >&2
			exit 2
			;;
	esac
	slash_mount_args="-v $slash_src:/slash-host:ro"
else
	slash_src=
fi
docker_security_args=
if [ "$bench_storage_kind" = fellow ]; then
	docker_security_args="--security-opt seccomp=unconfined"
	fellow_io_uring_security_opt=seccomp=unconfined
	# The workload evidence is emitted by the Fellow child process. vinyltest -q
	# hides that output, so it cannot prove which backend served the row.
	vtc_quiet=0
fi

case "$bench_code_generation:$bench_legacy_set_interning" in
	runtime:) benchmark_build_arm=runtime-candidate ;;
	legacy:0) benchmark_build_arm=legacy-direct ;;
	legacy:1) benchmark_build_arm=legacy-interned ;;
esac
if [ "$bench_code_generation" = legacy ] && [ "$vmod_build_src" = "$repo_dir" ]; then
	echo "legacy generation requires VMOD_BUILD_SRC to name the frozen legacy checkout" >&2
	exit 2
fi

build_dir=${BUILD_DIR:-}
if [ -z "$build_dir" ]; then
	if [ -d /private/tmp ]; then
		build_dir=/private/tmp/libvmod-cachetag-bench
	else
		build_dir=/tmp/libvmod-cachetag-bench
	fi
fi
build_dir="$build_dir/$benchmark_build_arm"
if [ "$benchmark_contract" = runtime-interning-decision-v1 ]; then
	if [ -s "$build_dir/benchmark-build-arm.env" ]; then
		skip_build=1
	elif [ "$skip_build" = 1 ]; then
		echo "decision arm cache is absent: $benchmark_build_arm" >&2
		exit 2
	fi
fi

timestamp=$(date -u +%Y%m%dT%H%M%SZ)
results_dir=${RESULTS_DIR:-"$repo_dir/benchmarks/results/$timestamp"}
mkdir -p "$build_dir" "$results_dir"
bench_result_id=${BENCH_RESULT_ID:-$(basename "$results_dir")}
bench_branch=$(git -C "$repo_dir" rev-parse --abbrev-ref HEAD 2>/dev/null || printf unknown)
docker_cidfile="$results_dir/docker.cid"
rm -f "$docker_cidfile"

cleanup_container() {
	if [ -r "$docker_cidfile" ]; then
		cid=$(cat "$docker_cidfile" 2>/dev/null || true)
		if [ -n "$cid" ]; then
			$docker_cmd stop "$cid" >/dev/null 2>&1 || true
		fi
	fi
}
trap cleanup_container INT TERM HUP EXIT

docker_cpuset_args=
if [ -n "$bench_cpuset_cpus" ]; then
	docker_cpuset_args="--cpuset-cpus $bench_cpuset_cpus"
fi

$docker_cmd run $docker_run_args $docker_security_args $docker_cpuset_args --rm \
	--cidfile "$docker_cidfile" \
	--label org.cachetag.benchmark=1 \
	--label "org.cachetag.benchmark.matrix=$bench_matrix" \
	--label "org.cachetag.benchmark.result_id=$bench_result_id" \
	--label "org.cachetag.benchmark.branch=$bench_branch" \
	--label "org.cachetag.benchmark.code_generation=$bench_code_generation" \
	--label "org.cachetag.benchmark.runtime_set_interning=${bench_runtime_set_interning:-none}" \
	--label "org.cachetag.benchmark.legacy_set_interning=${bench_legacy_set_interning:-none}" \
	-v "$vinyl_src:/vinyl-src:ro" \
	$slash_mount_args \
	-v "$repo_dir:/cachetag-host:ro" \
	-v "$vmod_build_src:/cachetag-build-host:ro" \
	-v "$xkey_src:/xkey-src:ro" \
	-v "$build_dir:/work" \
	-v "$results_dir:/results" \
	-e "OBJECTS=$objects" \
	-e "TAGS_PER_OBJECT=$tags_per_object" \
	-e "BENCH_PROFILE=$bench_profile" \
	-e "BENCH_MATRIX=$bench_matrix" \
	-e "BENCH_RESULT_ID=$bench_result_id" \
	-e "BENCH_CODE_GENERATION=$bench_code_generation" \
	-e "BENCH_RUNTIME_SET_INTERNING=$bench_runtime_set_interning" \
	-e "BENCH_LEGACY_SET_INTERNING=$bench_legacy_set_interning" \
	-e "BENCH_RUNTIME_INTERNING_DECISION=$bench_runtime_interning_decision" \
	-e "BENCH_FELLOW_VOLATILE_FALLBACK=$bench_fellow_volatile_fallback" \
	-e "BENCH_BUCKETS=$bench_buckets" \
	-e "BENCH_CLIENTS=$bench_clients" \
	-e "BENCH_WARM_SECONDS=$bench_warm_seconds" \
	-e "BENCH_WARM_PASSES=$bench_warm_passes" \
	-e "BENCH_WARM_CLIENT_SWEEP=$bench_warm_client_sweep" \
	-e "BENCH_RESIDENT_HIT_DRIVER=$bench_resident_hit_driver" \
	-e "BENCH_OHA_WORKER_THREADS=$bench_oha_worker_threads" \
	-e "BENCH_WARM_VALIDATE_HIT=$bench_warm_validate_hit" \
	-e "BENCH_RESIDENCY_VALIDATE_OBJECTS=$bench_residency_validate_objects" \
	-e "BENCH_HTTP_TIMEOUT=$bench_http_timeout" \
	-e "BENCH_TAG_UNIVERSE=$bench_tag_universe" \
	-e "BENCH_HOT_SET_OBJECTS=$bench_hot_set_objects" \
	-e "BENCH_TAG_LENGTH_CLASS=$bench_tag_length_class" \
	-e "BENCH_VALIDATE_TAG_SHAPE=$bench_validate_tag_shape" \
	-e "BENCH_PURGE_REQUESTS=$bench_purge_requests" \
	-e "BENCH_BULK_PURGE_CONCURRENCY=$bench_bulk_purge_concurrency" \
	-e "BENCH_PURGE_LATENCY_EXPECTED_WAL_RECORDS_PER_HEADER=$bench_purge_latency_expected_wal_records_per_header" \
	-e "BENCH_SKIP_PURGE=$bench_skip_purge" \
	-e "BENCH_EXPECT_FELLOW_ATTR_BYTES_PER_OBJECT=$bench_expect_fellow_attr_bytes_per_object" \
	-e "BENCH_PURGE_KEYS_PER_REQUEST=$bench_purge_keys_per_request" \
	-e "BENCH_PURGE_VALIDATE_OBJECTS=$bench_purge_validate_objects" \
	-e "BENCH_PURGE_SETTLE_MS=$bench_purge_settle_ms" \
	-e "BENCH_PURGE_VALIDATION_DELAY_MS=$bench_purge_validation_delay_ms" \
	-e "BENCH_PURGE_HIT_RECHECK_DELAY_MS=$bench_purge_hit_recheck_delay_ms" \
	-e "BENCH_ALLOW_STALE_AFTER_PURGE=$bench_allow_stale_after_purge" \
	-e "BENCH_ALLOW_LRU_NUKED=$bench_allow_lru_nuked" \
	-e "BENCH_PURGE_WINDOW_TIMEOUT_MS=$bench_purge_window_timeout_ms" \
	-e "BENCH_PURGE_WINDOW_CONCURRENCY=$bench_purge_window_concurrency" \
	-e "BENCH_CONCURRENT_SECONDS=$bench_concurrent_seconds" \
	-e "BENCH_CONCURRENT_READERS=$bench_concurrent_readers" \
	-e "BENCH_CONCURRENT_WRITERS=$bench_concurrent_writers" \
	-e "BENCH_CONCURRENT_PURGERS=$bench_concurrent_purgers" \
	-e "BENCH_CONCURRENT_TARGET_RPS=$bench_concurrent_target_rps" \
	-e "BENCH_CONCURRENT_PURGE_RATE=$bench_concurrent_purge_rate" \
	-e "BENCH_CONCURRENT_INSERT_EVERY=$bench_concurrent_insert_every" \
	-e "BENCH_PURGE_STORM_RATE=$bench_purge_storm_rate" \
	-e "BENCH_PURGE_STORM_DISTINCT=$bench_purge_storm_distinct" \
	-e "BENCH_PURGE_STORM_UNKNOWN_PERCENT=$bench_purge_storm_unknown_percent" \
	-e "BENCH_PURGE_STORM_SOFT_PERCENT=$bench_purge_storm_soft_percent" \
	-e "BENCH_POPULATED_MAP_ENTRIES=$bench_populated_map_entries" \
	-e "BENCH_RESIDENCY_SWEEP_SECONDS=$bench_residency_sweep_seconds" \
	-e "BENCH_RESIDENCY_SAMPLE_MS=$bench_residency_sample_ms" \
	-e "BENCH_PHASE4_PRE_SECONDS=$bench_phase4_pre_seconds" \
	-e "BENCH_PHASE4_SWEEP_SECONDS=$bench_phase4_sweep_seconds" \
	-e "BENCH_PHASE4_POST_SECONDS=$bench_phase4_post_seconds" \
	-e "BENCH_PHASE4_ATTRIBUTION_GUARD_MS=$bench_phase4_attribution_guard_ms" \
	-e "BENCH_PHASE5_HOLD_MS=$bench_phase5_hold_ms" \
	-e "BENCH_PHASE5_CAP_PURGES=$bench_phase5_cap_purges" \
	-e "BENCH_PHASE6_PRESSURE_BODY_BYTES=$bench_phase6_pressure_body_bytes" \
	-e "BENCH_PHASE6_QUIET_SECONDS=$bench_phase6_quiet_seconds" \
	-e "BENCH_MALLOC_CONF=$bench_malloc_conf" \
	-e "BENCH_MALLOC_ARENA_MAX=$bench_malloc_arena_max" \
	-e "BENCH_MALLOC_TRIM_THRESHOLD_=$bench_malloc_trim_threshold" \
        -e "BENCH_INSTRUMENT_OBJ_MTX=$bench_instrument_obj_mtx" \
        -e "CACHE_TAG_BENCH_INSTRUMENT_OBJ_MTX=$bench_instrument_obj_mtx" \
	-e "BENCH_VALIDATE_RESIDENCY=$bench_validate_residency" \
	-e "BENCH_RESTART_TAG_PROFILE=$bench_restart_tag_profile" \
	-e "BENCH_RESTART_TOUCH_PERCENT=$bench_restart_touch_percent" \
	-e "BENCH_EVICTION_STORAGE=$bench_eviction_storage" \
	-e "BENCH_COLD_RESIDENCY_STORAGE=$bench_cold_residency_storage" \
	-e "BENCH_BACKEND_BODY_BYTES=$bench_backend_body_bytes" \
	-e "BENCH_EVICTION_BODY_BYTES=$bench_eviction_body_bytes" \
	-e "BENCH_COLD_RESIDENCY_BODY_BYTES=$bench_cold_residency_body_bytes" \
	-e "BENCH_EVICTION_VALIDATE_OBJECTS=$bench_eviction_validate_objects" \
	-e "BENCH_HTTP_DISABLE_KEEPALIVES=$bench_http_disable_keepalives" \
	-e "BENCH_SYSTEM_SAMPLE_INTERVAL=$bench_system_sample_interval" \
	-e "BENCH_DETAILED_MEMORY_INTERVAL=$bench_detailed_memory_interval" \
	-e "BENCH_DETAILED_MEMORY_TIMEOUT=$bench_detailed_memory_timeout" \
	-e "BENCH_STORAGE=$bench_storage" \
	-e "CACHE_TAG_BENCH_TTL=$cache_tag_bench_ttl" \
	-e "CACHE_TAG_CHURN_COMPACT_EACH_CYCLE=$cache_tag_churn_compact_each_cycle" \
	-e "BENCH_STORAGE_KIND=$bench_storage_kind" \
		-e "BENCH_FELLOW_SIZE=$bench_fellow_size" \
		-e "BENCH_FELLOW_SEGMENT_SIZE=$bench_fellow_segment_size" \
		-e "BENCH_FELLOW_BLOCK_SIZE=$bench_fellow_block_size" \
		-e "BENCH_BUDDY_SIZE=$bench_buddy_size" \
		-e "BENCH_BUDDY_RESERVE_CHUNKS=$bench_buddy_reserve_chunks" \
		-e "BENCH_TIMEOUT_IDLE=$bench_timeout_idle" \
	-e "BENCH_BACKEND_IDLE_TIMEOUT=$bench_backend_idle_timeout" \
	-e "BENCH_CACHE_TAG_PERSIST=$bench_cache_tag_persist" \
		-e "BENCH_CACHE_TAG_WAL_FSYNC=$bench_cache_tag_wal_fsync" \
		-e "BENCH_CACHE_TAG_PURGE_HISTORY_MAX_ENTRIES=$bench_cache_tag_purge_history_max_entries" \
	-e "BENCH_STREAM1_EXPECT_CHECKPOINT=$bench_stream1_expect_checkpoint" \
	-e "BENCH_STREAM1_OVERLAP_PRESEED_ENTRIES=$bench_stream1_overlap_preseed_entries" \
	-e "BENCH_STREAM1_OVERLAP_READS=$bench_stream1_overlap_reads" \
		-e "BENCH_CACHE_TAG_SWEEP_INTERVAL=$bench_cache_tag_sweep_interval" \
		-e "BENCH_CACHE_TAG_VSC_PUBLISH_INTERVAL=$bench_cache_tag_vsc_publish_interval" \
		-e "BENCH_CACHE_TAG_SWEEP_BATCH_OBJECTS=$bench_cache_tag_sweep_batch_objects" \
		-e "BENCH_CACHE_TAG_SWEEP_BATCH_HOLD=$bench_cache_tag_sweep_batch_hold" \
		-e "BENCH_CACHE_TAG_SWEEP_BATCH_YIELD=$bench_cache_tag_sweep_batch_yield" \
		-e "BENCH_PURGEMAP_EXPECT_REBUILD=$bench_purgemap_expect_rebuild" \
	-e "BENCH_SHUTDOWN_DRAIN_SECONDS=$bench_shutdown_drain_seconds" \
	-e "BENCH_VINYL_THREAD_POOL_MAX=$bench_vinyl_thread_pool_max" \
	-e "BENCH_VINYL_THREAD_POOLS=$bench_vinyl_thread_pools" \
	-e "BENCH_CPUSET_CPUS=$bench_cpuset_cpus" \
	-e "BENCH_DRIVER_CPUSET_CPUS=$bench_driver_cpuset_cpus" \
	-e "BENCH_BACKEND_CPUSET_CPUS=$bench_backend_cpuset_cpus" \
	-e "BENCH_VINYL_CPUSET_CPUS=$bench_vinyl_cpuset_cpus" \
	-e "BENCH_DRIVER_GOMAXPROCS=$bench_driver_gomaxprocs" \
	-e "BENCH_BACKEND_GOMAXPROCS=$bench_backend_gomaxprocs" \
	-e "BENCH_DRIVER_GOGC=$bench_driver_gogc" \
	-e "BENCH_BACKEND_GOGC=$bench_backend_gogc" \
	-e "BENCH_DRIVER_GOMEMLIMIT=$bench_driver_gomemlimit" \
	-e "BENCH_BACKEND_GOMEMLIMIT=$bench_backend_gomemlimit" \
	-e "BENCHMARK_CONTRACT=$benchmark_contract" \
	-e "BENCH_FIXTURE_MANIFEST=$bench_fixture_manifest" \
	-e "BENCH_COMPARISON_MEMORY_ENDPOINTS=$bench_comparison_memory_endpoints" \
	-e "BENCH_MEMORY_POST_LOAD_QUIET_SECONDS=$bench_memory_post_load_quiet_seconds" \
	-e "BENCH_MEMORY_CONFIRMATION_QUIET_SECONDS=$bench_memory_confirmation_quiet_seconds" \
	-e "BUILD_PROVENANCE_MODE=$build_provenance_mode" \
	-e "BENCH_DRIVER_HEADROOM_REQUIRED=$bench_driver_headroom_required" \
	-e "BENCH_DRIVER_HEADROOM_TARGET_RPS=$bench_driver_headroom_target_rps" \
	-e "BENCH_DRIVER_HEADROOM_PROVEN_RPS=$bench_driver_headroom_proven_rps" \
	-e "BENCH_DRIVER_HEADROOM_SECONDS=$bench_driver_headroom_seconds" \
	-e "CHURN_CYCLES=$churn_cycles" \
	-e "RUNS=$runs" \
	-e "BENCH_WORKLOAD_FILTER=$bench_workload_filter" \
	-e "BENCH_INTERN_LIFECYCLE_HEADER_BYTES=$bench_intern_lifecycle_header_bytes" \
	-e "SKIP_BUILD=$skip_build" \
	-e "RUN_XKEY=$run_xkey" \
	-e "RUN_NOINDEX=$run_noindex" \
	-e "VTC_LOG_BYTES=$vtc_log_bytes" \
	-e "VTC_TIMEOUT=$vtc_timeout" \
	-e "VTC_QUIET=$vtc_quiet" \
	-e "PERF_MODE=$perf_mode" \
	-e "BENCH_PERF_RECORD=$bench_perf_record" \
	-e "BENCH_PERF_RECORD_SCOPE=$bench_perf_record_scope" \
	-e "BENCH_PERF_RECORD_PHASE=$bench_perf_record_phase" \
	-e "BENCH_PERF_RECORD_TARGET=$bench_perf_record_target" \
	-e "BENCH_PERF_RECORD_CALL_GRAPH=$bench_perf_record_call_graph" \
	-e "BENCH_PERF_RECORD_RUNS=$bench_perf_record_runs" \
	-e "BENCH_PERF_RECORD_WORKLOAD=$bench_perf_record_workload" \
	-e "BENCH_PERF_FREQ=$bench_perf_freq" \
	-e "BENCH_PERF_STAT=$bench_perf_stat" \
	-e "BENCH_PERF_STAT_RUNS=$bench_perf_stat_runs" \
	-e "BENCH_PERF_STAT_WORKLOAD=$bench_perf_stat_workload" \
	-e "BENCH_PERF_STAT_EVENTS=$bench_perf_stat_events" \
	-e "BENCH_STALE_DELIVER=$bench_stale_deliver" \
	-e "BENCH_BUILD_CFLAGS=$bench_build_cflags" \
	-e "BENCH_BUILD_CPPFLAGS=$bench_build_cppflags" \
	-e "BENCH_BUILD_LDFLAGS=$bench_build_ldflags" \
	-e "BENCH_VINYL_BUILD_PROFILE=$bench_vinyl_build_profile" \
	-e "BENCH_DOCKER_IMAGE_REF=$image" \
	-e "BENCH_DOCKER_IMAGE_ID=$image_id" \
	"$image" \
bash -lc '
set -euo pipefail
trap "chmod -R a+rX /results 2>/dev/null || true" EXIT

prefix=/work/prefix
if grep -Eq "^sbin_PROGRAMS[[:space:]]*=[[:space:]]*varnishd" /vinyl-src/bin/vinyld/Makefile.am; then
	export BENCH_ENGINE_FAMILY=varnish
	engine_daemon=varnishd
	engine_test=varnishtest
else
	export BENCH_ENGINE_FAMILY=vinyl
	engine_daemon=vinyld
	engine_test=vinyltest
fi
vinyl_build=/work/vinyl-build
vinyl_src_copy=/work/vinyl-src-copy
slash_src=/work/slash-src
cachetag_src=/work/cachetag-src
cachetag_build_commands=/work/cachetag-build-commands.log
xkey_build_commands=/work/xkey-build-commands.log
build_commands=$cachetag_build_commands
fellow_io_uring_compiled=not-applicable
fellow_io_uring_runtime_probe=not-applicable
slash_build_cflags=not-applicable
slash_build_cppflags=not-applicable
slash_build_ldflags=not-applicable
build_cflags=${BENCH_BUILD_CFLAGS:?BENCH_BUILD_CFLAGS is required}
build_cppflags=${BENCH_BUILD_CPPFLAGS-}
build_ldflags=${BENCH_BUILD_LDFLAGS-}
vinyl_build_profile=${BENCH_VINYL_BUILD_PROFILE:?BENCH_VINYL_BUILD_PROFILE is required}
# Vinyl appends -O0 -g -fno-inline when debugging symbols are enabled, and
# gcc honours the last -O. Explicit flags keep the measured binary optimized;
# frame pointers support the default perf call-graph unwinder.
case "$vinyl_build_profile" in
optimized)
	vinyl_build_cflags="-O2 -g -fno-omit-frame-pointer"
	vinyl_configure_debug_args=
	;;
debug)
	vinyl_build_cflags=
	vinyl_configure_debug_args=--enable-debugging-symbols
	;;
*)
	echo "unknown BENCH_VINYL_BUILD_PROFILE=$vinyl_build_profile" >&2
	exit 2
	;;
esac

case "$BENCH_CODE_GENERATION:$BENCH_LEGACY_SET_INTERNING:$BENCH_RUNTIME_SET_INTERNING" in
legacy:0:) cachetag_configure_arg=--disable-set-interning ;;
legacy:1:) cachetag_configure_arg=--enable-set-interning ;;
runtime::0|runtime::1) cachetag_configure_arg= ;;
*)
	echo "benchmark code generation and interning selections disagree" >&2
	exit 2
	;;
esac
if [ -n "$cachetag_configure_arg" ]; then
	cachetag_configure_args=$cachetag_configure_arg
else
	cachetag_configure_args=none
fi
case "$BENCH_CODE_GENERATION:$BENCH_LEGACY_SET_INTERNING" in
	runtime:) benchmark_build_arm=runtime-candidate ;;
	legacy:0) benchmark_build_arm=legacy-direct ;;
	legacy:1) benchmark_build_arm=legacy-interned ;;
esac
if [ "$BENCHMARK_CONTRACT" = runtime-interning-decision-v1 ]; then
	build_arm_marker=/work/benchmark-build-arm.env
	if [ -s "$build_arm_marker" ]; then
		cached_build_arm=$(sed -n "s/^benchmark_build_arm=//p" "$build_arm_marker")
		test "$cached_build_arm" = "$benchmark_build_arm" || {
			echo "decision build cache belongs to $cached_build_arm, not $benchmark_build_arm" >&2
			exit 1
		}
	else
		printf "benchmark_build_arm=%s\n" "$benchmark_build_arm" > "$build_arm_marker"
	fi
fi

log_command() {
	printf "+ " >> "$build_commands"
	printf "%q " "$@" >> "$build_commands"
	printf "\n" >> "$build_commands"
}

run_logged() {
	log_command "$@"
	"$@" 2>&1 | tee -a "$build_commands"
}

preflight_slash_src=none
if [ "${BENCH_STORAGE_KIND}" = fellow ] || [ "${BENCH_STORAGE_KIND}" = buddy ]; then
	preflight_slash_src=/slash-host
fi
preflight_xkey_src=none
if [ "${RUN_XKEY}" = 1 ]; then
	preflight_xkey_src=/xkey-src
fi
BUILD_PROVENANCE_HARNESS_SRC=/cachetag-host \
	sh /cachetag-host/benchmarks/build_provenance.sh identity \
	/cachetag-build-host /vinyl-src "$preflight_slash_src" "$preflight_xkey_src" \
	"$BENCH_STORAGE_KIND" ignored

if [ "${SKIP_BUILD}" != 1 ]; then
	if [ "${BENCH_STORAGE_KIND}" = fellow ] || [ "${BENCH_STORAGE_KIND}" = buddy ]; then
		rm -f /work/slash-build-flags.env
	fi
	if [ "${BENCH_STORAGE_KIND}" = fellow ]; then
		rm -f /work/fellow-io-uring-build.env
	fi
	rm -rf "$prefix" "$vinyl_build" "$vinyl_src_copy" "$slash_src" "$cachetag_src"
	mkdir -p "$prefix" "$vinyl_build" "$vinyl_src_copy" "$slash_src" "$cachetag_src"
	: > "$cachetag_build_commands"

	tar -C /vinyl-src -cf - . | tar -C "$vinyl_src_copy" -xf -
	# Vinyl trunk makes the bundled vtest2 version.h with "cd vtest2 && make
	# version.h", which only works when building in the source tree. We build
	# out of tree, so make it in the source copy, where VPATH and
	# -I$(srcdir)/vtest2 find it.
	if [ -f "$vinyl_src_copy/bin/vinyltest/vtest2/Makefile" ]; then
		make -C "$vinyl_src_copy/bin/vinyltest/vtest2" version.h
	fi

	cd "$vinyl_build"
	(
		cd "$vinyl_src_copy"
		sh ./autogen.sh
	)
	if [ -n "$vinyl_build_cflags" ]; then
		run_logged env CFLAGS="$vinyl_build_cflags" "$vinyl_src_copy"/configure --prefix="$prefix" --with-unwind \
			--enable-developer-warnings $vinyl_configure_debug_args \
			--disable-stack-protector --with-persistent-storage
	else
		run_logged "$vinyl_src_copy"/configure --prefix="$prefix" --with-unwind \
			--enable-developer-warnings $vinyl_configure_debug_args \
			--disable-stack-protector --with-persistent-storage
	fi
	run_logged make -j"$(nproc)" V=1
	run_logged make install V=1

	export PKG_CONFIG_PATH="$prefix/lib/pkgconfig:$prefix/lib/aarch64-linux-gnu/pkgconfig:$prefix/lib/x86_64-linux-gnu/pkgconfig"
	export PATH="$prefix/sbin:$prefix/bin:$PATH"
	export LD_LIBRARY_PATH="$prefix/lib:$prefix/lib/vinyl-cache:${LD_LIBRARY_PATH:-}"

	if [ "${BENCH_STORAGE_KIND}" = fellow ] || [ "${BENCH_STORAGE_KIND}" = buddy ]; then
		tar -C /slash-host --exclude=.git -cf - . | tar -C "$slash_src" -xf -
		cd "$slash_src"
		apply_slash_patch_stack() {
			local patch_dir=$1
			local patch tmp status
			local -a patches reverse_patches
			shift

			if [ "$#" -gt 0 ]; then
				patches=("$@")
			else
				shopt -s nullglob
				patches=("$patch_dir"/*.patch)
				shopt -u nullglob
			fi
			if [ "${#patches[@]}" -eq 0 ]; then
				return 0
			fi

			reverse_patches=()
			for ((i = ${#patches[@]} - 1; i >= 0; i--)); do
				reverse_patches+=("${patches[$i]}")
			done

			tmp=$(mktemp -d)
			status=0
			tar -C . -cf - . | tar -C "$tmp" -xf -
			(
				cd "$tmp"
				for patch in "${reverse_patches[@]}"; do
					git apply --reverse --check -C0 "$patch" >/dev/null 2>&1 || exit 1
					git apply --reverse -C0 "$patch" >/dev/null 2>&1 || exit 1
				done
				for patch in "${patches[@]}"; do
					git apply --check "$patch" >/dev/null 2>&1 || exit 1
					git apply "$patch" >/dev/null 2>&1 || exit 1
				done
			) || status=$?
			rm -rf "$tmp"
			if [ "$status" -eq 0 ]; then
				printf "slash patch stack already applied: %s (%u patches)\n" "$patch_dir" "${#patches[@]}"
				return 0
			fi

			for patch in "${patches[@]}"; do
				if git apply --check "$patch" >/dev/null 2>&1; then
					git apply "$patch"
				elif git apply --reverse --check -C0 "$patch" >/dev/null 2>&1; then
					printf "slash patch already applied: %s\n" "$(basename "$patch")"
				else
					git apply "$patch"
				fi
			done
		}
		# Buddy is the allocator control and builds from unpatched Slash.
		if [ "${BENCH_STORAGE_KIND}" = fellow ]; then
			apply_slash_patch_stack /cachetag-build-host/patches/fellow
		fi
		mkdir -p m4
		cp "$vinyl_src_copy"/m4/ax_*.m4 m4/
		cat > m4/ax_execinfo.m4 <<'"'"'M4EOF'"'"'
AC_DEFUN([AX_EXECINFO], [
	AC_CHECK_HEADERS([execinfo.h])
	AC_SEARCH_LIBS([backtrace], [execinfo], [$1], [$2])
])
M4EOF
		slash_include_flags="-I$vinyl_build/include -I$vinyl_build/lib/libvsc"
		# An include-only CFLAGS override suppresses the default optimization flags.
		slash_build_cflags="$build_cflags $slash_include_flags"
		slash_build_cppflags="$build_cppflags $slash_include_flags"
		slash_build_ldflags="$build_ldflags"
		run_logged env CPPFLAGS="$slash_build_cppflags" CFLAGS="$slash_build_cflags" LDFLAGS="$slash_build_ldflags" VINYLSRC="$vinyl_src_copy" ./bootstrap --prefix="$prefix"
		run_logged make -j"$(nproc)" V=1
		case "${BENCH_STORAGE_KIND}" in
			fellow) slash_compile_objects="libvmod_slash_la-fellow_storage:fellow_storage libfellow_la-fellow_io_uring:fellow_io_uring" ;;
			buddy) slash_compile_objects="libvmod_slash_la-fellow_storage:fellow_storage libbuddy_la-buddy:buddy" ;;
		esac
		for slash_compile_object in $slash_compile_objects; do
			slash_object=${slash_compile_object%%:*}
			slash_source=${slash_compile_object#*:}
			slash_compile_line=$(grep -F -- "-MT ${slash_object}.lo" "$build_commands" | grep -F -- "${slash_source}.c" | tail -n 1 || true)
			test -n "$slash_compile_line" || { echo "Slash build did not compile production object ${slash_object}.lo" >&2; exit 1; }
			slash_optimization=$(printf "%s\n" "$slash_compile_line" | awk "{ for (i = 1; i <= NF; i++) if (\$i ~ /^-O/) value = \$i } END { print value }")
			case "$slash_optimization" in
				-O1|-O2|-O3|-Ofast|-Og|-Os) ;;
				*) echo "Slash compile is not optimized for ${slash_source}.c: ${slash_compile_line}" >&2; exit 1 ;;
			esac
			case " $slash_compile_line " in
				*" -fno-inline "*) echo "Slash compile disables inlining for ${slash_source}.c: ${slash_compile_line}" >&2; exit 1 ;;
			esac
		done
		printf "cflags=%s\ncppflags=%s\nldflags=%s\n" \
			"$slash_build_cflags" "$slash_build_cppflags" "$slash_build_ldflags" \
			> /work/slash-build-flags.env
		if [ "${BENCH_STORAGE_KIND}" = fellow ]; then
			test -f /usr/include/liburing.h
			grep -F "checking for liburing.h... yes" "$build_commands" >/dev/null
			grep -F "uring:        yes" "$build_commands" >/dev/null
			grep -Fx "#define HAVE_LIBURING_H 1" config.h >/dev/null
			grep -F "fellow_io_uring.c" "$build_commands" >/dev/null
			ldd src/.libs/libvmod_slash.so | grep -F "liburing.so" >/dev/null
			fellow_io_uring_compiled=1
			printf "compiled=%s\n" "$fellow_io_uring_compiled" \
				> /work/fellow-io-uring-build.env
		fi
	fi

	tar -C /cachetag-build-host \
		--exclude=.git \
		--exclude=Makefile \
		--exclude=Makefile.in \
		--exclude=aclocal.m4 \
		--exclude=autom4te.cache \
		--exclude=build-aux \
		--exclude=config.h \
		--exclude=config.h.in \
		--exclude=config.log \
		--exclude=config.status \
		--exclude=configure \
		--exclude="configure~" \
		--exclude=.deps \
		--exclude=.libs \
		--exclude=benchmarks/results \
		--exclude=benchmarks/remote-results \
		--exclude="_build" \
		--exclude=libtool \
		--exclude="libvmod-cachetag-*" \
		--exclude=m4 \
		--exclude=tests \
		--exclude="*.la" \
		--exclude="*.lo" \
		--exclude="*.o" \
		--exclude="*.tar.gz" \
		-cf - . | tar -C "$cachetag_src" -xf -

	cd "$cachetag_src"
	if [ -n "$cachetag_configure_arg" ]; then
		run_logged env CPPFLAGS="$build_cppflags" CFLAGS="$build_cflags" LDFLAGS="$build_ldflags" ./bootstrap --prefix="$prefix" "$cachetag_configure_arg"
	else
		run_logged env CPPFLAGS="$build_cppflags" CFLAGS="$build_cflags" LDFLAGS="$build_ldflags" ./bootstrap --prefix="$prefix"
	fi
	run_logged make -j"$(nproc)" V=1
else
	test -x "$prefix/bin/$engine_test"
	test -x "$prefix/sbin/$engine_daemon"
	test -f "$cachetag_src/src/.libs/libvmod_cachetag.so"
	if [ "${BENCH_STORAGE_KIND}" = fellow ] || [ "${BENCH_STORAGE_KIND}" = buddy ]; then
		test -f "$slash_src/src/.libs/libvmod_slash.so"
		test -r /work/slash-build-flags.env
		slash_build_cflags=$(sed -n "s/^cflags=//p" /work/slash-build-flags.env)
		slash_build_cppflags=$(sed -n "s/^cppflags=//p" /work/slash-build-flags.env)
		slash_build_ldflags=$(sed -n "s/^ldflags=//p" /work/slash-build-flags.env)
		if [ "${BENCH_STORAGE_KIND}" = fellow ]; then
			test -r /work/fellow-io-uring-build.env
			fellow_io_uring_compiled=$(sed -n "s/^compiled=//p" /work/fellow-io-uring-build.env)
		fi
	fi
	test -f "$cachetag_build_commands"
fi
if [ "${BENCH_STORAGE_KIND}" = fellow ]; then
	test "$fellow_io_uring_compiled" = 1
	cat > /tmp/cachetag-fellow-io-uring-probe.c <<EOF
#include <liburing.h>
int main(void) {
	struct io_uring ring;
	int result = io_uring_queue_init(2, &ring, 0);
	if (result == 0)
		io_uring_queue_exit(&ring);
	return result != 0;
}
EOF
	gcc -o /tmp/cachetag-fellow-io-uring-probe /tmp/cachetag-fellow-io-uring-probe.c -luring
	/tmp/cachetag-fellow-io-uring-probe
	fellow_io_uring_runtime_probe=passed
	test "$fellow_io_uring_runtime_probe" = passed
fi

export PKG_CONFIG_PATH="$prefix/lib/pkgconfig:$prefix/lib/aarch64-linux-gnu/pkgconfig:$prefix/lib/x86_64-linux-gnu/pkgconfig"
export PATH="$prefix/sbin:$prefix/bin:$PATH"
export LD_LIBRARY_PATH="$prefix/lib:$prefix/lib/vinyl-cache:${LD_LIBRARY_PATH:-}"

engine_api="${BENCH_ENGINE_FAMILY}api"
engine_include_dir=$(pkg-config --variable=pkgincludedir "$engine_api")
engine_vmod_dir=$(pkg-config --variable=vmoddir "$engine_api")
case "$engine_include_dir" in
	"$prefix"/*) ;;
	*) echo "unexpected $engine_api include directory: $engine_include_dir" >&2; exit 1 ;;
esac
case "$engine_vmod_dir" in
	"$prefix"/*) ;;
	*) echo "unexpected $engine_api VMOD directory: $engine_vmod_dir" >&2; exit 1 ;;
esac

mkdir -p /results/workloads
mkdir -p /results/fixtures
for scenario in mostly-unique-bound mostly-shared-bound uniform-cyclic hot-set ordinary-body-4k; do
	case ",$BENCH_PROFILE," in
		*,$scenario,*)
			python3 /cachetag-host/benchmarks/generate_benchmark_fixture.py \
				--scenario "$scenario" --objects "$OBJECTS" \
				--tags-per-object "$TAGS_PER_OBJECT" \
				--tag-length-class "$BENCH_TAG_LENGTH_CLASS" --out-dir /results/fixtures
			;;
	esac
done

if ! command -v go >/dev/null 2>&1; then
	echo "the benchmark harness requires Go inside the benchmark container; run scripts/remote-benchmark.sh setup to build the current image" >&2
	exit 1
fi
if [ "${BENCH_RESIDENT_HIT_DRIVER}" = oha ]; then
	command -v oha >/dev/null 2>&1 || { echo "BENCH_RESIDENT_HIT_DRIVER=oha requires oha in the benchmark image" >&2; exit 1; }
	oha --version | grep -Fx "oha 1.16.0" >/dev/null || { echo "benchmark image has an unexpected oha version" >&2; exit 1; }
fi
export GOCACHE=/work/go-cache
mkdir -p "$GOCACHE"
go build -o /work/cachetag-http-workload-driver \
	/cachetag-host/benchmarks/http_workload_driver.go
go build -o /work/cachetag-benchmark-backend \
	/cachetag-host/benchmarks/http_backend.go
driver_command="env GOMAXPROCS=${BENCH_DRIVER_GOMAXPROCS} GOGC=${BENCH_DRIVER_GOGC} GOMEMLIMIT=${BENCH_DRIVER_GOMEMLIMIT} /work/cachetag-http-workload-driver"
backend_command="env GOMAXPROCS=${BENCH_BACKEND_GOMAXPROCS} GOGC=${BENCH_BACKEND_GOGC} GOMEMLIMIT=${BENCH_BACKEND_GOMEMLIMIT} /work/cachetag-benchmark-backend"
oha_command="oha"
if [ -n "${BENCH_DRIVER_CPUSET_CPUS}" ]; then
	driver_command="taskset -c ${BENCH_DRIVER_CPUSET_CPUS} ${driver_command}"
	oha_command="taskset -c ${BENCH_DRIVER_CPUSET_CPUS} oha"
fi
if [ -n "${BENCH_BACKEND_CPUSET_CPUS}" ]; then
	backend_command="taskset -c ${BENCH_BACKEND_CPUSET_CPUS} ${backend_command}"
fi

if [ "${BENCH_DRIVER_HEADROOM_REQUIRED}" = 1 ] && [ "${BENCH_RESIDENT_HIT_DRIVER}" = oha ]; then
	headroom_required_rps=$(( (BENCH_DRIVER_HEADROOM_TARGET_RPS * 120 + 99) / 100 ))
	headroom_connections=$(printf "%s\n" "$BENCH_WARM_CLIENT_SWEEP" | tr "," "\n" | tail -n 1)
	[ -n "$headroom_connections" ] || headroom_connections=$BENCH_CLIENTS
	$backend_command 127.0.0.1 18081 0 > /results/driver-headroom.backend.log 2>&1 &
	headroom_backend_pid=$!
	for attempt in $(seq 1 100); do
		grep -q "^ready " /results/driver-headroom.backend.log 2>/dev/null && break
		sleep 0.05
	done
	grep -q "^ready " /results/driver-headroom.backend.log || { kill "$headroom_backend_pid" 2>/dev/null || true; echo "headroom backend failed to start" >&2; exit 1; }
	if ! $oha_command -z "${BENCH_DRIVER_HEADROOM_SECONDS}s" -c "$headroom_connections" \
		--worker-threads "$BENCH_OHA_WORKER_THREADS" --http-version 1.1 --no-tui --no-color --no-pre-lookup \
		-w -t 2s --connect-timeout 1s --disable-compression --output-format json \
		http://127.0.0.1:18081/__bench_trivial > /results/driver-headroom.oha.json; then
		kill "$headroom_backend_pid" 2>/dev/null || true
		echo "oha driver headroom workload failed" >&2
		exit 1
	fi
	kill "$headroom_backend_pid" 2>/dev/null || true
	wait "$headroom_backend_pid" 2>/dev/null || true
	headroom_achieved=$(python3 - <<PY
import json
with open("/results/driver-headroom.oha.json", encoding="utf-8") as handle:
    result = json.load(handle)
if result["statusCodeDistribution"] != {"200": sum(result["statusCodeDistribution"].values())}:
    raise SystemExit("oha headroom observed a non-200 response")
if sum(result["errorDistribution"].values()) != 0:
    raise SystemExit("oha headroom recorded request errors")
print(result["summary"]["requestsPerSec"])
PY
)
	awk -v actual="$headroom_achieved" -v required="$headroom_required_rps" "BEGIN { exit !(actual >= required) }" || {
		echo "oha driver headroom achieved $headroom_achieved RPS, requires $headroom_required_rps" >&2
		exit 1
	}
	BENCH_DRIVER_HEADROOM_PROVEN_RPS=$headroom_achieved
	export BENCH_DRIVER_HEADROOM_PROVEN_RPS
fi

if [ "${BENCH_DRIVER_HEADROOM_REQUIRED}" = 1 ] && [ "${BENCH_RESIDENT_HIT_DRIVER}" != oha ]; then
	headroom_required_rps=$(( (BENCH_DRIVER_HEADROOM_TARGET_RPS * 120 + 99) / 100 ))
	# Probe above the admission boundary. A finite slot schedule at exactly the
	# required rate reports fractionally less once start/stop overhead is part
	# of the measured elapsed time.
	headroom_probe_rps=$(( (headroom_required_rps * 105 + 99) / 100 ))
	if [ "$headroom_probe_rps" -le "$headroom_required_rps" ]; then
		headroom_probe_rps=$((headroom_required_rps + 1))
	fi
	$backend_command 127.0.0.1 18081 0 > /results/driver-headroom.backend.log 2>&1 &
	headroom_backend_pid=$!
	for attempt in $(seq 1 100); do
		grep -q "^ready " /results/driver-headroom.backend.log 2>/dev/null && break
		sleep 0.05
	done
	grep -q "^ready " /results/driver-headroom.backend.log || { kill "$headroom_backend_pid" 2>/dev/null || true; echo "headroom backend failed to start" >&2; exit 1; }
	if ! BENCH_CONCURRENT_TARGET_RPS="$headroom_probe_rps" \
		BENCH_CONCURRENT_SECONDS="$BENCH_DRIVER_HEADROOM_SECONDS" \
		BENCH_CONCURRENT_READERS="$BENCH_CLIENTS" BENCH_HEADROOM_PATH=/__bench_trivial \
		BENCH_WARM_CLIENT_SWEEP= \
		$driver_command 127.0.0.1 18081 1 driver-headroom explicit-purge 1 none /results/driver-headroom.driver; then
		kill "$headroom_backend_pid" 2>/dev/null || true
		echo "driver headroom workload failed" >&2
		exit 1
	fi
	kill "$headroom_backend_pid" 2>/dev/null || true
	wait "$headroom_backend_pid" 2>/dev/null || true
	headroom_errors=$(sed -n "s/^driver_headroom_errors=//p" /results/driver-headroom.driver)
	headroom_achieved=$(sed -n "s/^driver_headroom_achieved_rps=//p" /results/driver-headroom.driver)
	[ "$headroom_errors" = 0 ] || { echo "driver headroom recorded errors=$headroom_errors" >&2; exit 1; }
	awk -v actual="$headroom_achieved" -v required="$headroom_required_rps" "BEGIN { exit !(actual >= required) }" || {
		echo "driver headroom achieved $headroom_achieved RPS, requires $headroom_required_rps" >&2
		exit 1
	}
	BENCH_DRIVER_HEADROOM_PROVEN_RPS=$headroom_achieved
	export BENCH_DRIVER_HEADROOM_PROVEN_RPS
fi

if [ "${RUN_XKEY}" = 1 ]; then
	build_commands=$xkey_build_commands
	: > "$build_commands"
	rm -rf /results/xkey-build
	mkdir -p /results/xkey-build
	cd /results/xkey-build
	/cachetag-host/benchmarks/xkey/verify-source.sh /xkey-src > xkey-source.env
	expected_compat_sha=$(awk "NR == 1 { print \$1 }" /cachetag-host/benchmarks/xkey/compat/cache_varnishd.h.sha256)
	actual_compat_sha=$(sha256sum /cachetag-host/benchmarks/xkey/compat/cache/cache_varnishd.h | awk "{print \$1}")
	test -n "$expected_compat_sha" && test "$expected_compat_sha" = "$actual_compat_sha" || {
		echo "xkey compatibility artifact hash mismatch" >&2
		exit 1
	}
	cp -a /cachetag-host/benchmarks/xkey/compat compat
	mkdir -p config
	cp /cachetag-host/benchmarks/xkey/config/xkey-benchmark-config-v1.h \
		config/config.h
	cmp -s /cachetag-host/benchmarks/xkey/config/xkey-benchmark-config-v1.h \
		config/config.h || {
		echo "xkey configuration staging changed config.h" >&2
		exit 1
	}
	cp /xkey-src/src/vmod_xkey.c vmod_xkey.c
	cmp -s vmod_xkey.c /xkey-src/src/vmod_xkey.c || {
		echo "xkey source staging changed vmod_xkey.c" >&2
		exit 1
	}
	run_logged python3 /vinyl-src/lib/libvcc/vmodtool.py --strict --boilerplate \
		-o vcc_xkey_if /xkey-src/src/vmod_xkey.vcc
	run_logged python3 /vinyl-src/lib/libvsc/vsctool.py -c /xkey-src/src/xkey.vsc
	run_logged python3 /vinyl-src/lib/libvsc/vsctool.py -h /xkey-src/src/xkey.vsc
	xkey_cflags="$build_cflags -fPIC -DPIC"
	xkey_cflags="$xkey_cflags -Iconfig -Icompat -I. -I/xkey-src/src -I$vinyl_build"
	xkey_cflags="$xkey_cflags -I$vinyl_build/include -I$engine_include_dir"
	xkey_cflags="$xkey_cflags -I/vinyl-src/include"
	xkey_cflags="$xkey_cflags -I/vinyl-src/bin/vinyld -I/vinyl-src/lib/libvgz"
	xkey_cflags="$xkey_cflags -I/vinyl-src/lib/libvsc -I/vinyl-src/lib/libvinyl"
	xkey_cflags="$xkey_cflags -I/vinyl-src/lib/libvinylapi"
	xkey_cflags="$xkey_cflags -Wall -Werror -Wno-format-y2k"
	xkey_cflags="$xkey_cflags -Wstrict-prototypes -Wmissing-prototypes"
	xkey_cflags="$xkey_cflags -Werror=missing-field-initializers"
	xkey_cflags="$xkey_cflags -Wpointer-arith -Wreturn-type -Wwrite-strings"
	xkey_cflags="$xkey_cflags -Wcast-qual -Wswitch -Wshadow"
	xkey_cflags="$xkey_cflags -Wunused-parameter -Wcast-align"
	xkey_cflags="$xkey_cflags -Wchar-subscripts -Wnested-externs"
	xkey_cflags="$xkey_cflags -Wextra -Wno-sign-compare"
	run_logged cc $build_cppflags $xkey_cflags -c vmod_xkey.c -o vmod_xkey.o
	run_logged cc $build_cppflags $xkey_cflags -c VSC_xkey.c -o VSC_xkey.o
	run_logged cc $build_cppflags $xkey_cflags -c vcc_xkey_if.c -o vcc_xkey_if.o
	run_logged cc $build_cflags $build_ldflags -shared -o libvmod_xkey.so vmod_xkey.o VSC_xkey.o vcc_xkey_if.o
	xkey_flag=--include-xkey
	provenance_xkey_src=/xkey-src
else
	build_commands=$xkey_build_commands
	: > "$build_commands"
	printf "+ xkey disabled\n" >> "$build_commands"
	printf "xkey disabled\n" > /work/no-xkey-binary
	xkey_flag=
	provenance_xkey_src=none
fi

build_commands=/work/benchmark-build-commands.log
cat "$cachetag_build_commands" "$xkey_build_commands" > "$build_commands"

provenance_slash=none
provenance_slash_patch_set=none
if [ "${BENCH_STORAGE_KIND}" = fellow ] || [ "${BENCH_STORAGE_KIND}" = buddy ]; then
	provenance_slash=/slash-host
	if [ "${BENCH_STORAGE_KIND}" = fellow ]; then
		provenance_slash_patch_set=reference-fellow-13
	else
		provenance_slash_patch_set=buddy-unpatched
	fi
fi
if [ "${RUN_XKEY}" = 1 ]; then
	provenance_xkey_binary=/results/xkey-build/libvmod_xkey.so
else
	provenance_xkey_binary=/work/no-xkey-binary
fi
provenance_env=(
	BUILD_PROVENANCE_XKEY_COMPAT_ARTIFACT=/cachetag-host/benchmarks/xkey/compat/cache/cache_varnishd.h
	BUILD_PROVENANCE_XKEY_CONFIG_ARTIFACT=/cachetag-host/benchmarks/xkey/config/xkey-benchmark-config-v1.h
	BUILD_PROVENANCE_CACHETAG_BINARY="$cachetag_src/src/.libs/libvmod_cachetag.so"
	BUILD_PROVENANCE_VINYL_BINARY="$prefix/sbin/$engine_daemon"
	BUILD_PROVENANCE_XKEY_BINARY="$provenance_xkey_binary"
	BUILD_PROVENANCE_BUILD_COMMANDS_FILE="$build_commands"
	BUILD_PROVENANCE_DOCKERFILE=/cachetag-host/docker/vinyl-cache-ubuntu-build.Dockerfile
	BUILD_PROVENANCE_IMAGE_REF="$BENCH_DOCKER_IMAGE_REF"
	BUILD_PROVENANCE_IMAGE_ID="$BENCH_DOCKER_IMAGE_ID"
	BUILD_PROVENANCE_CFLAGS="$build_cflags"
	BUILD_PROVENANCE_CPPFLAGS="$build_cppflags"
	BUILD_PROVENANCE_LDFLAGS="$build_ldflags"
	BUILD_PROVENANCE_VINYL_PROFILE="$vinyl_build_profile"
	BUILD_PROVENANCE_VINYL_CFLAGS="$vinyl_build_cflags"
	BUILD_PROVENANCE_SLASH_PATCH_SET="$provenance_slash_patch_set"
	BUILD_PROVENANCE_HARNESS_SRC=/cachetag-host
	BUILD_PROVENANCE_CODE_GENERATION="$BENCH_CODE_GENERATION"
	BUILD_PROVENANCE_LEGACY_SET_INTERNING="${BENCH_LEGACY_SET_INTERNING:-none}"
	BUILD_PROVENANCE_CACHETAG_CONFIGURE_ARGS="$cachetag_configure_args"
)
if [ "${SKIP_BUILD}" = 1 ]; then
	env "${provenance_env[@]}" sh /cachetag-host/benchmarks/build_provenance.sh verify \
		/cachetag-build-host /vinyl-src "$provenance_slash" "$provenance_xkey_src" "$BENCH_STORAGE_KIND" \
		/work/build-provenance.env
fi
env "${provenance_env[@]}" sh /cachetag-host/benchmarks/build_provenance.sh record \
	/cachetag-build-host /vinyl-src "$provenance_slash" "$provenance_xkey_src" "$BENCH_STORAGE_KIND" \
	/work/build-provenance.env
cp /work/build-provenance.env /results/build-provenance.env
binary_identity_file="/work/${benchmark_build_arm}-binary.env"
current_cachetag_binary_sha=$(sed -n "s/^cachetag_binary_sha256=//p" /work/build-provenance.env)
current_vinyl_binary_sha=$(sed -n "s/^vinyl_binary_sha256=//p" /work/build-provenance.env)
if [ "$BENCHMARK_CONTRACT" = runtime-interning-decision-v1 ] && [ "${SKIP_BUILD}" = 1 ]; then
	test -s "$binary_identity_file" || { echo "cached decision build has no binary identity" >&2; exit 1; }
	test "$current_cachetag_binary_sha" = "$(sed -n "s/^cachetag_binary_sha256=//p" "$binary_identity_file")" || {
		echo "cached VMOD binary hash changed within $benchmark_build_arm" >&2
		exit 1
	}
	test "$current_vinyl_binary_sha" = "$(sed -n "s/^vinyl_binary_sha256=//p" "$binary_identity_file")" || {
		echo "cached Vinyl binary hash changed within $benchmark_build_arm" >&2
		exit 1
	}
else
	{
		printf "benchmark_build_arm=%s\n" "$benchmark_build_arm"
		printf "cachetag_binary_sha256=%s\n" "$current_cachetag_binary_sha"
		printf "vinyl_binary_sha256=%s\n" "$current_vinyl_binary_sha"
	} > "$binary_identity_file"
fi
cp "$binary_identity_file" /results/build-artifact-identity.env

noindex_flag=
if [ "${RUN_NOINDEX}" = 0 ]; then
	noindex_flag=--skip-noindex
fi

slash_vmod_path=
if [ "$BENCH_STORAGE_KIND" = fellow ] || [ "$BENCH_STORAGE_KIND" = buddy ]; then
	slash_vmod_path="$slash_src/src/.libs/libvmod_slash.so"
fi
cachetag_persist_flag=
if [ "$BENCH_CACHE_TAG_PERSIST" = 1 ]; then
	cachetag_persist_flag=--cachetag-persist
fi
fixture_flag=
case ",$BENCH_PROFILE," in
	*,cms-trace-static-v1,*|*,cms-trace-hot-set-v1,*) fixture_flag="--fixture-manifest $BENCH_FIXTURE_MANIFEST" ;;
esac

python3 /cachetag-host/benchmarks/generate_cachetag_benchmark_vtc.py \
	--out-dir /results/workloads \
	--objects "$OBJECTS" \
	--tags-per-object "$TAGS_PER_OBJECT" \
	--storage "$BENCH_STORAGE" \
	--eviction-storage "$BENCH_EVICTION_STORAGE" \
	--cold-residency-storage "$BENCH_COLD_RESIDENCY_STORAGE" \
	--vinyl-thread-pool-max "$BENCH_VINYL_THREAD_POOL_MAX" \
	--vinyl-thread-pools "$BENCH_VINYL_THREAD_POOLS" \
	--driver-command "$driver_command" \
	--backend-command "$backend_command" \
	--backend-body-bytes "$BENCH_BACKEND_BODY_BYTES" \
	--eviction-body-bytes "$BENCH_EVICTION_BODY_BYTES" \
	--cold-residency-body-bytes "$BENCH_COLD_RESIDENCY_BODY_BYTES" \
	--storage-kind "$BENCH_STORAGE_KIND" \
	--fellow-size "$BENCH_FELLOW_SIZE" \
	--fellow-segment-size "$BENCH_FELLOW_SEGMENT_SIZE" \
	--fellow-block-size "$BENCH_FELLOW_BLOCK_SIZE" \
	--buddy-size "$BENCH_BUDDY_SIZE" \
	--buddy-reserve-chunks "$BENCH_BUDDY_RESERVE_CHUNKS" \
	--slash-vmod-path "$slash_vmod_path" \
	--timeout-idle "$BENCH_TIMEOUT_IDLE" \
	--backend-idle-timeout "$BENCH_BACKEND_IDLE_TIMEOUT" \
	--cachetag-wal-fsync "$BENCH_CACHE_TAG_WAL_FSYNC" \
	--shutdown-drain-seconds "$BENCH_SHUTDOWN_DRAIN_SECONDS" \
	--profile "$BENCH_PROFILE" \
	$cachetag_persist_flag \
	$noindex_flag \
	$xkey_flag \
	$fixture_flag

if [ "$BENCH_INTERN_LIFECYCLE_HEADER_BYTES" != 0 ]; then
	lifecycle_timing_arg=
	if [ "$BENCH_INSTRUMENT_OBJ_MTX" = 1 ]; then
		lifecycle_timing_arg=--expect-benchmark-timing
	fi
	python3 /cachetag-host/benchmarks/generate_intern_lifecycle_vtc.py \
		--out-dir /results/workloads --objects "$OBJECTS" \
		--storage "$BENCH_STORAGE" --clients "$BENCH_CLIENTS" \
		--vinyl-thread-pool-max "$BENCH_VINYL_THREAD_POOL_MAX" \
		--vinyl-thread-pools "$BENCH_VINYL_THREAD_POOLS" \
		--driver-command "$driver_command" --backend-command "$backend_command" \
		--backend-body-bytes "$BENCH_BACKEND_BODY_BYTES" \
		--set-header-bytes "$BENCH_INTERN_LIFECYCLE_HEADER_BYTES" \
		$lifecycle_timing_arg
fi

runtime_mode_manifest=/results/workloads/runtime-mode.env
test -s "$runtime_mode_manifest" || { echo "generated runtime-mode manifest is missing" >&2; exit 1; }
# shellcheck disable=SC1090
. "$runtime_mode_manifest"
test "$code_generation" = "$BENCH_CODE_GENERATION" || {
	echo "generated code generation disagrees with the request" >&2
	exit 1
}
case "$BENCH_CODE_GENERATION" in
	runtime)
		test "$requested_runtime_set_interning" = "$BENCH_RUNTIME_SET_INTERNING" &&
			test "$rendered_runtime_set_interning" = "$BENCH_RUNTIME_SET_INTERNING" || {
			echo "requested and rendered runtime interning modes disagree" >&2
			exit 1
		}
		expected_effective_mode=$BENCH_RUNTIME_SET_INTERNING
		;;
	legacy)
		test "$requested_runtime_set_interning" = none &&
			test "$rendered_runtime_set_interning" = none || {
			echo "legacy generation rendered a runtime constructor argument" >&2
			exit 1
		}
		expected_effective_mode=$BENCH_LEGACY_SET_INTERNING
		;;
esac
test "$effective_set_interning" = "$expected_effective_mode" || {
	echo "generated effective interning mode disagrees with the selected arm" >&2
	exit 1
}

/cachetag-host/benchmarks/capture_system_metadata.sh /results/system.env
cohort_system_env=/results/system.env
if [ -s /results/host-system.env ]; then
	cohort_system_env=/results/host-system.env
fi
benchmark_cohort_fingerprint=$(
	{
		sh /cachetag-host/benchmarks/comparison_cohort_material.sh \
			"$cohort_system_env" /results/build-provenance.env
		printf "%s\n" "$BENCH_VINYL_CPUSET_CPUS" "$BENCH_DRIVER_CPUSET_CPUS" "$BENCH_BACKEND_CPUSET_CPUS"
		printf "%s\n" "$BENCH_DRIVER_GOMAXPROCS" "$BENCH_BACKEND_GOMAXPROCS" "$BENCH_DRIVER_GOGC" "$BENCH_BACKEND_GOGC" "$BENCH_DRIVER_GOMEMLIMIT" "$BENCH_BACKEND_GOMEMLIMIT"
		printf "%s\n" "$BENCH_VINYL_THREAD_POOL_MAX" "$BENCH_VINYL_THREAD_POOLS"
		# The measured VCL is part of the cohort: a one-call row and a
		# two-call row must never merge (benchmarks/rules/BR-017).
		printf "bench_stale_deliver=%s\n" "$BENCH_STALE_DELIVER"
		# R0 and R1 deliberately share one candidate binary. The rendered mode is
		# recorded separately and checked by the decision contract, rather than
		# turning the two runtime arms into different hardware cohorts.
		printf "code_generation=%s\n" "$code_generation"
		# Counter attachment changes the measured process. Keep selection and
		# event sets inside the judged cohort identity (BR-017/BR-024).
		printf "bench_perf_stat_contract=%s|%s|%s|%s\n" "$BENCH_PERF_STAT" "$BENCH_PERF_STAT_RUNS" "$BENCH_PERF_STAT_WORKLOAD" "$BENCH_PERF_STAT_EVENTS"
	} | sha256sum | awk "{print \$1}"
)
decision_cohort_fingerprint=
if [ "$BENCHMARK_CONTRACT" = runtime-interning-decision-v1 ]; then
	decision_cohort_fingerprint=$(
		{
			sh /cachetag-host/benchmarks/decision_cohort_material.sh \
				"$cohort_system_env" /results/build-provenance.env
			printf "%s\n" "$BENCH_VINYL_CPUSET_CPUS" "$BENCH_DRIVER_CPUSET_CPUS" "$BENCH_BACKEND_CPUSET_CPUS"
			printf "%s\n" "$BENCH_DRIVER_GOMAXPROCS" "$BENCH_BACKEND_GOMAXPROCS" "$BENCH_DRIVER_GOGC" "$BENCH_BACKEND_GOGC" "$BENCH_DRIVER_GOMEMLIMIT" "$BENCH_BACKEND_GOMEMLIMIT"
			printf "%s\n" "$BENCH_VINYL_THREAD_POOL_MAX" "$BENCH_VINYL_THREAD_POOLS"
			printf "bench_stale_deliver=%s\n" "$BENCH_STALE_DELIVER"
			printf "bench_perf_stat_contract=%s|%s|%s|%s\n" "$BENCH_PERF_STAT" "$BENCH_PERF_STAT_RUNS" "$BENCH_PERF_STAT_WORKLOAD" "$BENCH_PERF_STAT_EVENTS"
		} | sha256sum | awk "{print \$1}"
	)
fi
purge_latency_cohort_fingerprint=
if [ "$BENCHMARK_CONTRACT" = persistent-purge-latency-screen-v1 ]; then
	purge_latency_cohort_fingerprint=$(
		{
			sh /cachetag-host/benchmarks/purge_latency_cohort_material.sh \
				"$cohort_system_env" /results/build-provenance.env
			printf "%s\n" "$BENCH_VINYL_CPUSET_CPUS" "$BENCH_DRIVER_CPUSET_CPUS" "$BENCH_BACKEND_CPUSET_CPUS"
			printf "%s\n" "$BENCH_DRIVER_GOMAXPROCS" "$BENCH_BACKEND_GOMAXPROCS" "$BENCH_DRIVER_GOGC" "$BENCH_BACKEND_GOGC" "$BENCH_DRIVER_GOMEMLIMIT" "$BENCH_BACKEND_GOMEMLIMIT"
			printf "%s\n" "$BENCH_VINYL_THREAD_POOL_MAX" "$BENCH_VINYL_THREAD_POOLS"
			printf "contract=%s\n" "$BENCHMARK_CONTRACT"
			printf "shape=%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n" "$BENCH_PROFILE" "$OBJECTS" "$BENCH_BUCKETS" "$TAGS_PER_OBJECT" "$BENCH_PURGE_REQUESTS" "$BENCH_PURGE_KEYS_PER_REQUEST" "$BENCH_BULK_PURGE_CONCURRENCY" "$BENCH_STALE_DELIVER" "$BENCH_CODE_GENERATION" "$BENCH_RUNTIME_SET_INTERNING"
			printf "fellow=%s|%s|%s|%s|%s|%s|%s\n" "$BENCH_STORAGE_KIND" "$BENCH_STORAGE" "$BENCH_FELLOW_SIZE" "$BENCH_FELLOW_SEGMENT_SIZE" "$BENCH_FELLOW_BLOCK_SIZE" "$BENCH_CACHE_TAG_PERSIST" "$BENCH_CACHE_TAG_WAL_FSYNC"
			printf "runtime=%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n" "$RUNS" "$RUN_XKEY" "$RUN_NOINDEX" "$BENCH_OHA_WORKER_THREADS" "$BENCH_FELLOW_VOLATILE_FALLBACK" "$BENCH_CACHE_TAG_PURGE_HISTORY_MAX_ENTRIES" "$BENCH_CACHE_TAG_SWEEP_INTERVAL" "$BENCH_CACHE_TAG_SWEEP_BATCH_OBJECTS" "$BENCH_CACHE_TAG_SWEEP_BATCH_HOLD" "$BENCH_CACHE_TAG_SWEEP_BATCH_YIELD"
		} | sha256sum | awk "{print \$1}"
	)
fi
metadata_fixture_manifest=none
metadata_fixture_name=
metadata_fixture_fingerprint=
generated_fixture_manifest="/results/fixtures/${BENCH_PROFILE}.manifest.json"
if [ -f "$generated_fixture_manifest" ]; then
	metadata_fixture_manifest=$generated_fixture_manifest
elif [ -f "$BENCH_FIXTURE_MANIFEST" ]; then
	case ",$BENCH_PROFILE," in
		*,cms-trace-static-v1,*|*,cms-trace-hot-set-v1,*) metadata_fixture_manifest=$BENCH_FIXTURE_MANIFEST ;;
	esac
fi
if [ "$metadata_fixture_manifest" != none ]; then
	metadata_fixture_name=$(python3 -c "import json,sys; print(json.load(open(sys.argv[1], encoding=\"utf-8\"))[\"fixture\"])" "$metadata_fixture_manifest")
	metadata_fixture_fingerprint=$(python3 -c "import json,sys; print(json.load(open(sys.argv[1], encoding=\"utf-8\"))[\"expected\"][\"fixture_fingerprint\"])" "$metadata_fixture_manifest")
fi
{
	printf "vinyld=%s\n" "$prefix/sbin/$engine_daemon"
	ldd "$prefix/sbin/$engine_daemon" 2>&1 || true
} > /results/vinyld-allocator-linkage.txt

{
	printf "date_utc=%s\n" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
	printf "engine_family=%s\n" "$BENCH_ENGINE_FAMILY"
	printf "vinyl_revision=%s\n" "$(git -C /vinyl-src rev-parse --short HEAD 2>/dev/null || true)"
		printf "harness_revision=%s\n" "$(git -C /cachetag-host rev-parse --short HEAD 2>/dev/null || true)"
		printf "cachetag_revision=%s\n" "$(git -C /cachetag-build-host rev-parse --short HEAD 2>/dev/null || true)"
	if [ "$BENCH_STORAGE_KIND" = fellow ] || [ "$BENCH_STORAGE_KIND" = buddy ]; then
		printf "slash_revision=%s\n" "$(git -C /slash-host rev-parse --short HEAD 2>/dev/null || true)"
	else
		printf "slash_revision=\n"
	fi
	if [ "$RUN_XKEY" = 1 ]; then
		printf "xkey_revision=%s\n" "$(git -C /xkey-src rev-parse HEAD)"
		printf "xkey_source_verified=0.28.0@7abe0e2a59a685b4ea8626ff1a3fe9c60a037368\n"
	else
		printf "xkey_revision=\n"
		printf "xkey_source_verified=not-run\n"
	fi
	printf "objects=%s\n" "$OBJECTS"
	printf "tags_per_object=%s\n" "$TAGS_PER_OBJECT"
	printf "bench_profile=%s\n" "$BENCH_PROFILE"
	printf "bench_matrix=%s\n" "$BENCH_MATRIX"
	printf "bench_result_id=%s\n" "$BENCH_RESULT_ID"
		printf "bench_code_generation=%s\n" "$BENCH_CODE_GENERATION"
		printf "bench_runtime_set_interning_requested=%s\n" "$requested_runtime_set_interning"
		printf "bench_runtime_set_interning_rendered=%s\n" "$rendered_runtime_set_interning"
		printf "bench_legacy_set_interning=%s\n" "${BENCH_LEGACY_SET_INTERNING:-none}"
		printf "bench_effective_set_interning=%s\n" "$effective_set_interning"
		printf "benchmark_build_arm=%s\n" "$benchmark_build_arm"
		printf "rendered_cachetag_vcl_files=%s\n" "$rendered_cachetag_vcl_files"
		printf "rendered_workloads_sha256=%s\n" "$rendered_workloads_sha256"
		printf "generator_sha256=%s\n" "$generator_sha256"
		if [ "$BENCH_INTERN_LIFECYCLE_HEADER_BYTES" != 0 ]; then
			# The lifecycle VTC is generated after runtime-mode.env. Its separate
			# identity prevents the placeholder profile from claiming provenance.
			printf "intern_lifecycle_manifest_sha256=%s\n" "$(sha256sum /results/workloads/intern-lifecycle.env | cut -d " " -f 1)"
			sed -n -e "s/^rendered_workloads_sha256=/intern_lifecycle_rendered_workloads_sha256=/p" \
				-e "s/^generator_sha256=/intern_lifecycle_generator_sha256=/p" \
				/results/workloads/intern-lifecycle.env
		fi
		printf "summarizer_sha256=%s\n" "$(sha256sum /cachetag-host/benchmarks/summarize_results.py | cut -d " " -f 1)"
	printf "cachetag_configure_args=%s\n" "$cachetag_configure_args"
	printf "bench_buckets=%s\n" "$BENCH_BUCKETS"
	printf "bench_clients=%s\n" "$BENCH_CLIENTS"
		printf "bench_warm_seconds=%s\n" "$BENCH_WARM_SECONDS"
		printf "bench_warm_passes=%s\n" "$BENCH_WARM_PASSES"
		printf "bench_warm_client_sweep=%s\n" "$BENCH_WARM_CLIENT_SWEEP"
		printf "bench_resident_hit_driver=%s\n" "$BENCH_RESIDENT_HIT_DRIVER"
		printf "bench_oha_worker_threads=%s\n" "$BENCH_OHA_WORKER_THREADS"
		printf "bench_fellow_volatile_fallback=%s\n" "$BENCH_FELLOW_VOLATILE_FALLBACK"
	printf "bench_warm_validate_hit=%s\n" "$BENCH_WARM_VALIDATE_HIT"
	printf "bench_residency_validate_objects=%s\n" "$BENCH_RESIDENCY_VALIDATE_OBJECTS"
	printf "bench_http_timeout=%s\n" "$BENCH_HTTP_TIMEOUT"
	printf "bench_tag_universe=%s\n" "$BENCH_TAG_UNIVERSE"
	printf "bench_hot_set_objects=%s\n" "$BENCH_HOT_SET_OBJECTS"
	printf "bench_tag_length_class=%s\n" "$BENCH_TAG_LENGTH_CLASS"
	printf "bench_validate_tag_shape=%s\n" "$BENCH_VALIDATE_TAG_SHAPE"
	printf "bench_purge_requests=%s\n" "$BENCH_PURGE_REQUESTS"
	printf "bench_bulk_purge_concurrency=%s\n" "$BENCH_BULK_PURGE_CONCURRENCY"
	printf "bench_purge_latency_expected_wal_records_per_header=%s\n" "$BENCH_PURGE_LATENCY_EXPECTED_WAL_RECORDS_PER_HEADER"
	printf "bench_skip_purge=%s\n" "$BENCH_SKIP_PURGE"
	printf "bench_expect_fellow_attr_bytes_per_object=%s\n" "$BENCH_EXPECT_FELLOW_ATTR_BYTES_PER_OBJECT"
	printf "bench_purge_keys_per_request=%s\n" "$BENCH_PURGE_KEYS_PER_REQUEST"
	printf "bench_purge_validate_objects=%s\n" "$BENCH_PURGE_VALIDATE_OBJECTS"
	printf "bench_purge_settle_ms=%s\n" "$BENCH_PURGE_SETTLE_MS"
	printf "bench_purge_validation_delay_ms=%s\n" "$BENCH_PURGE_VALIDATION_DELAY_MS"
	printf "bench_purge_hit_recheck_delay_ms=%s\n" "$BENCH_PURGE_HIT_RECHECK_DELAY_MS"
	printf "bench_allow_stale_after_purge=%s\n" "$BENCH_ALLOW_STALE_AFTER_PURGE"
	printf "bench_allow_lru_nuked=%s\n" "$BENCH_ALLOW_LRU_NUKED"
	printf "bench_purge_window_timeout_ms=%s\n" "$BENCH_PURGE_WINDOW_TIMEOUT_MS"
	printf "bench_purge_window_concurrency=%s\n" "$BENCH_PURGE_WINDOW_CONCURRENCY"
	printf "bench_concurrent_seconds=%s\n" "$BENCH_CONCURRENT_SECONDS"
	printf "bench_concurrent_readers=%s\n" "$BENCH_CONCURRENT_READERS"
	printf "bench_concurrent_writers=%s\n" "$BENCH_CONCURRENT_WRITERS"
	printf "bench_concurrent_purgers=%s\n" "$BENCH_CONCURRENT_PURGERS"
	printf "bench_concurrent_target_rps=%s\n" "$BENCH_CONCURRENT_TARGET_RPS"
	printf "bench_concurrent_purge_rate=%s\n" "$BENCH_CONCURRENT_PURGE_RATE"
	printf "bench_concurrent_insert_every=%s\n" "$BENCH_CONCURRENT_INSERT_EVERY"
	printf "bench_purge_storm_rate=%s\n" "$BENCH_PURGE_STORM_RATE"
	printf "bench_purge_storm_distinct=%s\n" "$BENCH_PURGE_STORM_DISTINCT"
	printf "bench_purge_storm_unknown_percent=%s\n" "$BENCH_PURGE_STORM_UNKNOWN_PERCENT"
	printf "bench_purge_storm_soft_percent=%s\n" "$BENCH_PURGE_STORM_SOFT_PERCENT"
	printf "bench_populated_map_entries=%s\n" "$BENCH_POPULATED_MAP_ENTRIES"
	printf "bench_residency_sweep_seconds=%s\n" "$BENCH_RESIDENCY_SWEEP_SECONDS"
	printf "bench_residency_sample_ms=%s\n" "$BENCH_RESIDENCY_SAMPLE_MS"
	printf "bench_phase4_pre_seconds=%s\n" "$BENCH_PHASE4_PRE_SECONDS"
	printf "bench_phase4_sweep_seconds=%s\n" "$BENCH_PHASE4_SWEEP_SECONDS"
	printf "bench_phase4_post_seconds=%s\n" "$BENCH_PHASE4_POST_SECONDS"
	printf "bench_phase4_attribution_guard_ms=%s\n" "$BENCH_PHASE4_ATTRIBUTION_GUARD_MS"
	printf "bench_phase5_hold_ms=%s\n" "$BENCH_PHASE5_HOLD_MS"
	printf "bench_phase5_cap_purges=%s\n" "$BENCH_PHASE5_CAP_PURGES"
	printf "bench_phase6_pressure_body_bytes=%s\n" "$BENCH_PHASE6_PRESSURE_BODY_BYTES"
	printf "bench_phase6_quiet_seconds=%s\n" "$BENCH_PHASE6_QUIET_SECONDS"
	printf "bench_malloc_conf=%s\n" "$BENCH_MALLOC_CONF"
	printf "bench_malloc_arena_max=%s\n" "$BENCH_MALLOC_ARENA_MAX"
	printf "bench_malloc_trim_threshold=%s\n" "$BENCH_MALLOC_TRIM_THRESHOLD_"
	printf "bench_instrument_obj_mtx=%s\n" "$BENCH_INSTRUMENT_OBJ_MTX"
	printf "bench_validate_residency=%s\n" "$BENCH_VALIDATE_RESIDENCY"
	printf "bench_restart_tag_profile=%s\n" "$BENCH_RESTART_TAG_PROFILE"
	printf "bench_restart_touch_percent=%s\n" "$BENCH_RESTART_TOUCH_PERCENT"
	printf "bench_eviction_storage=%s\n" "$BENCH_EVICTION_STORAGE"
	printf "bench_cold_residency_storage=%s\n" "$BENCH_COLD_RESIDENCY_STORAGE"
	printf "bench_backend_body_bytes=%s\n" "$BENCH_BACKEND_BODY_BYTES"
	printf "bench_eviction_body_bytes=%s\n" "$BENCH_EVICTION_BODY_BYTES"
	printf "bench_cold_residency_body_bytes=%s\n" "$BENCH_COLD_RESIDENCY_BODY_BYTES"
	printf "bench_eviction_validate_objects=%s\n" "$BENCH_EVICTION_VALIDATE_OBJECTS"
	printf "bench_system_sample_interval=%s\n" "$BENCH_SYSTEM_SAMPLE_INTERVAL"
	printf "bench_detailed_memory_interval=%s\n" "$BENCH_DETAILED_MEMORY_INTERVAL"
	printf "bench_detailed_memory_timeout=%s\n" "$BENCH_DETAILED_MEMORY_TIMEOUT"
	printf "bench_storage=%s\n" "$BENCH_STORAGE"
	printf "cache_tag_bench_ttl=%s\n" "$CACHE_TAG_BENCH_TTL"
	printf "cache_tag_churn_compact_each_cycle=%s\n" "$CACHE_TAG_CHURN_COMPACT_EACH_CYCLE"
	printf "bench_storage_kind=%s\n" "$BENCH_STORAGE_KIND"
	printf "bench_fellow_size=%s\n" "$BENCH_FELLOW_SIZE"
	printf "bench_fellow_segment_size=%s\n" "$BENCH_FELLOW_SEGMENT_SIZE"
	printf "bench_fellow_block_size=%s\n" "$BENCH_FELLOW_BLOCK_SIZE"
	printf "slash_build_cflags=%s\n" "$slash_build_cflags"
	printf "slash_build_cppflags=%s\n" "$slash_build_cppflags"
	printf "slash_build_ldflags=%s\n" "$slash_build_ldflags"
	printf "fellow_io_uring_compiled=%s\n" "$fellow_io_uring_compiled"
	printf "fellow_io_uring_runtime_probe=%s\n" "$fellow_io_uring_runtime_probe"
	printf "fellow_io_uring_security_opt=%s\n" "'"$fellow_io_uring_security_opt"'"
	printf "bench_buddy_size=%s\n" "$BENCH_BUDDY_SIZE"
	printf "bench_buddy_reserve_chunks=%s\n" "$BENCH_BUDDY_RESERVE_CHUNKS"
	printf "bench_cache_tag_persist=%s\n" "$BENCH_CACHE_TAG_PERSIST"
	printf "bench_cache_tag_wal_fsync=%s\n" "$BENCH_CACHE_TAG_WAL_FSYNC"
	printf "bench_cache_tag_purge_history_max_entries=%s\n" "$BENCH_CACHE_TAG_PURGE_HISTORY_MAX_ENTRIES"
	printf "bench_stream1_expect_checkpoint=%s\n" "$BENCH_STREAM1_EXPECT_CHECKPOINT"
	printf "bench_stream1_overlap_preseed_entries=%s\n" "$BENCH_STREAM1_OVERLAP_PRESEED_ENTRIES"
	printf "bench_stream1_overlap_reads=%s\n" "$BENCH_STREAM1_OVERLAP_READS"
		printf "bench_cache_tag_sweep_interval=%s\n" "$BENCH_CACHE_TAG_SWEEP_INTERVAL"
		printf "bench_cache_tag_vsc_publish_interval=%s\n" "$BENCH_CACHE_TAG_VSC_PUBLISH_INTERVAL"
	printf "bench_cache_tag_sweep_batch_objects=%s\n" "$BENCH_CACHE_TAG_SWEEP_BATCH_OBJECTS"
	printf "bench_cache_tag_sweep_batch_hold=%s\n" "$BENCH_CACHE_TAG_SWEEP_BATCH_HOLD"
	printf "bench_cache_tag_sweep_batch_yield=%s\n" "$BENCH_CACHE_TAG_SWEEP_BATCH_YIELD"
	printf "bench_purgemap_expect_rebuild=%s\n" "$BENCH_PURGEMAP_EXPECT_REBUILD"
	printf "bench_vinyl_thread_pool_max=%s\n" "$BENCH_VINYL_THREAD_POOL_MAX"
	printf "bench_vinyl_thread_pools=%s\n" "$BENCH_VINYL_THREAD_POOLS"
	printf "bench_vinyl_configured_worker_ceiling=%s\n" "$((BENCH_VINYL_THREAD_POOL_MAX * BENCH_VINYL_THREAD_POOLS))"
	printf "bench_cpuset_cpus=%s\n" "$BENCH_CPUSET_CPUS"
	printf "bench_driver_cpuset_cpus=%s\n" "$BENCH_DRIVER_CPUSET_CPUS"
	printf "bench_backend_cpuset_cpus=%s\n" "$BENCH_BACKEND_CPUSET_CPUS"
	printf "bench_vinyl_cpuset_cpus=%s\n" "$BENCH_VINYL_CPUSET_CPUS"
	printf "bench_driver_gomaxprocs=%s\n" "$BENCH_DRIVER_GOMAXPROCS"
	printf "bench_backend_gomaxprocs=%s\n" "$BENCH_BACKEND_GOMAXPROCS"
	printf "bench_driver_gogc=%s\n" "$BENCH_DRIVER_GOGC"
	printf "bench_backend_gogc=%s\n" "$BENCH_BACKEND_GOGC"
	printf "bench_driver_gomemlimit=%s\n" "$BENCH_DRIVER_GOMEMLIMIT"
	printf "bench_backend_gomemlimit=%s\n" "$BENCH_BACKEND_GOMEMLIMIT"
	printf "benchmark_contract=%s\n" "$BENCHMARK_CONTRACT"
	printf "decision_cohort_fingerprint=%s\n" "$decision_cohort_fingerprint"
	printf "purge_latency_cohort_fingerprint=%s\n" "$purge_latency_cohort_fingerprint"
	printf "benchmark_cohort_fingerprint=%s\n" "$benchmark_cohort_fingerprint"
	printf "bench_fixture_manifest=%s\n" "$metadata_fixture_manifest"
	printf "fixture_name=%s\n" "$metadata_fixture_name"
	printf "fixture_fingerprint=%s\n" "$metadata_fixture_fingerprint"
	printf "required_cache_main_endpoints=%s\n" "post_load,post_load_confirmation,post_warm_diagnostic,post_invalidation,lifecycle"
	printf "bench_driver_headroom_required=%s\n" "$BENCH_DRIVER_HEADROOM_REQUIRED"
	printf "bench_driver_headroom_target_rps=%s\n" "$BENCH_DRIVER_HEADROOM_TARGET_RPS"
	printf "bench_driver_headroom_proven_rps=%s\n" "$BENCH_DRIVER_HEADROOM_PROVEN_RPS"
	printf "churn_cycles=%s\n" "$CHURN_CYCLES"
	printf "runs=%s\n" "$RUNS"
	printf "bench_workload_filter=%s\n" "$BENCH_WORKLOAD_FILTER"
	printf "bench_intern_lifecycle_header_bytes=%s\n" "$BENCH_INTERN_LIFECYCLE_HEADER_BYTES"
	printf "run_xkey=%s\n" "$RUN_XKEY"
	printf "run_noindex=%s\n" "$RUN_NOINDEX"
	printf "vtc_log_bytes=%s\n" "$VTC_LOG_BYTES"
	printf "vtc_timeout=%s\n" "$VTC_TIMEOUT"
	printf "vtc_quiet=%s\n" "$VTC_QUIET"
	printf "perf_mode=%s\n" "$PERF_MODE"
	printf "bench_perf_record=%s\n" "$BENCH_PERF_RECORD"
	printf "bench_perf_record_scope=%s\n" "$BENCH_PERF_RECORD_SCOPE"
	printf "bench_perf_record_phase=%s\n" "$BENCH_PERF_RECORD_PHASE"
	printf "bench_perf_record_target=%s\n" "$BENCH_PERF_RECORD_TARGET"
	printf "bench_perf_record_call_graph=%s\n" "$BENCH_PERF_RECORD_CALL_GRAPH"
	printf "bench_perf_record_runs=%s\n" "$BENCH_PERF_RECORD_RUNS"
	printf "bench_perf_record_workload=%s\n" "$BENCH_PERF_RECORD_WORKLOAD"
	printf "bench_perf_freq=%s\n" "$BENCH_PERF_FREQ"
	printf "bench_perf_stat=%s\n" "$BENCH_PERF_STAT"
	printf "bench_perf_stat_runs=%s\n" "$BENCH_PERF_STAT_RUNS"
	printf "bench_perf_stat_workload=%s\n" "$BENCH_PERF_STAT_WORKLOAD"
	printf "bench_perf_stat_events=%s\n" "$BENCH_PERF_STAT_EVENTS"
	printf "bench_stale_deliver=%s\n" "$BENCH_STALE_DELIVER"
	printf "bench_build_cflags=%s\n" "$BENCH_BUILD_CFLAGS"
	printf "bench_build_cppflags=%s\n" "$BENCH_BUILD_CPPFLAGS"
	printf "bench_build_ldflags=%s\n" "$BENCH_BUILD_LDFLAGS"
	printf "vinyl_build_profile=%s\n" "$vinyl_build_profile"
	printf "vinyl_build_cflags=%s\n" "$vinyl_build_cflags"
	printf "image=%s\n" "'"$image"'"
	printf "image_id=%s\n" "$BENCH_DOCKER_IMAGE_ID"
	printf "docker_command=%s\n" "'"$docker_cmd"'"
	printf "docker_run_args=%s\n" "'"$docker_run_args"'"
} > /results/metadata.env

cd "$cachetag_src/src"

save_symbol_artifacts() {
	engine_vmod_relative=${engine_vmod_dir#"$prefix"/}
	test "$engine_vmod_relative" != "$engine_vmod_dir" || {
		echo "VMOD directory is not below benchmark prefix: $engine_vmod_dir" >&2
		exit 1
	}
	mkdir -p /results/symbols/cachetag-src/src/.libs \
		/results/symbols/work \
		/results/symbols/tmp \
		/results/symbols/prefix/bin \
		/results/symbols/prefix/sbin \
		"/results/symbols/prefix/$engine_vmod_relative"
	cp -a "$cachetag_src/src/.libs"/libvmod_cachetag.so* \
		/results/symbols/cachetag-src/src/.libs/ 2>/dev/null || true
	cp -a /work/cachetag-http-workload-driver /work/cachetag-benchmark-backend \
		/results/symbols/work/ 2>/dev/null || true
	cp -a "$build_commands" /results/build-commands.log 2>/dev/null || true
	find /tmp -path "*/vgc.so" -type f -exec cp -a {} /results/symbols/tmp/ \; \
		2>/dev/null || true
	find /tmp -path "*/vmod_cache/_vmod_cachetag*" -type f \
		-exec cp -a {} /results/symbols/tmp/ \; 2>/dev/null || true
	cp -a "$prefix/bin/$engine_test" /results/symbols/prefix/bin/ 2>/dev/null || true
	cp -a "$prefix/sbin/$engine_daemon" /results/symbols/prefix/sbin/ 2>/dev/null || true
	cp -a "$engine_vmod_dir"/libvmod_*.so* \
		"/results/symbols/prefix/$engine_vmod_relative/" 2>/dev/null || true
	if [ -d /results/xkey-build ]; then
		mkdir -p /results/symbols/xkey-build
		cp -a /results/xkey-build/libvmod_xkey.so \
			/results/symbols/xkey-build/ 2>/dev/null || true
	fi
	if { [ "$BENCH_STORAGE_KIND" = fellow ] || [ "$BENCH_STORAGE_KIND" = buddy ]; } && [ -d "$slash_src/src/.libs" ]; then
		mkdir -p /results/symbols/slash-src/src/.libs
		cp -a "$slash_src/src/.libs"/libvmod_slash.so* \
			/results/symbols/slash-src/src/.libs/ 2>/dev/null || true
	fi
	{
		printf "date_utc=%s\n" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
		find /results/symbols -type f -print | sort | while read -r path; do
			printf "%s\t" "${path#/results/}"
			file "$path" 2>/dev/null || true
		done
	} > /results/symbols/manifest.txt
}

prime_perf_buildid_cache() {
	if ! command -v perf >/dev/null 2>&1; then
		return
	fi
	find /results/symbols -type f -print | sort | while read -r path; do
		case "$(file -b "$path" 2>/dev/null || true)" in
			ELF*)
				perf buildid-cache -a "$path" >/dev/null 2>&1 || true
				;;
		esac
	done
}

perf_record_enabled() {
	case "$BENCH_PERF_RECORD" in
		1|yes|true|on|required) return 0 ;;
		*) return 1 ;;
	esac
}

perf_stat_enabled() {
	case "$BENCH_PERF_STAT" in
		1|yes|true|on|required) return 0 ;;
		*) return 1 ;;
	esac
}

# A CSV that names an event but counted nothing (blocked PMU, paranoid
# setting, virtualised host) is not a measurement. Say so instead of letting
# an empty file read as a zero.
perf_stat_counted() {
	test -s "$1" || return 1
	awk -F, -v requested="$BENCH_PERF_STAT_EVENTS" "\$3 != \"\" && index(requested, \$3) > 0 && \$1 ~ /^[0-9]+([.][0-9]+)?\$/ { found = 1 } END { exit !found }" "$1"
}

write_perf_stat_unavailable() {
	{
		printf "workload=%s\n" "$name"
		printf "run=%s\n" "$run"
		printf "phase=warm\n"
		printf "target=vinyld\n"
		printf "requested=%s\n" "$BENCH_PERF_STAT"
		printf "reason=%s\n" "$1"
	} > "$2"
	printf "WARNING: perf stat requested but unavailable for %s run %s (%s)\n" \
		"$name" "$run" "$1" | tee -a /results/summary.txt
}

should_perf_record_run() {
	case "$BENCH_PERF_RECORD_RUNS" in
		all) ;;
		""|*[!0-9]*)
			return 1
			;;
		*)
			if [ "$run" -gt "$BENCH_PERF_RECORD_RUNS" ]; then
				return 1
			fi
			;;
	esac
	if [ -n "$BENCH_PERF_RECORD_WORKLOAD" ] &&
	    [ "$name" != "$BENCH_PERF_RECORD_WORKLOAD" ]; then
		return 1
	fi
	return 0
}

should_perf_stat_run() {
	case "$BENCH_PERF_STAT_RUNS" in
		all) ;;
		*)
			if [ "$run" -gt "$BENCH_PERF_STAT_RUNS" ]; then
				return 1
			fi
			;;
	esac
	if [ -n "$BENCH_PERF_STAT_WORKLOAD" ] &&
	    [ "$name" != "$BENCH_PERF_STAT_WORKLOAD" ]; then
		return 1
	fi
	return 0
}

write_perf_reports() {
	perf_data=$1
	report_prefix=$2

	if [ ! -s "$perf_data" ]; then
		return
	fi
	prime_perf_buildid_cache
	perf buildid-list -i "$perf_data" > "${report_prefix}.perf-buildids.txt" \
		2> "${report_prefix}.perf-buildids.err" || true
	perf report -i "$perf_data" --stdio --no-children \
		--no-inline --sort comm,dso,symbol > "${report_prefix}.perf-report.txt" \
		2> "${report_prefix}.perf-report.err" || true
	perf report -i "$perf_data" --stdio --children \
		--no-inline --sort comm,dso,symbol > "${report_prefix}.perf-report-children.txt" \
		2> "${report_prefix}.perf-report-children.err" || true
	# 20,000 lines was roughly the first thousand samples of a 14K-sample
	# phase, a head that misrepresented the phase. Keep a larger
	# head for reading and a complete one-line-per-sample folded file for
	# aggregation; the folded file is small enough to retain in full.
	perf script -i "$perf_data" --no-inline 2> "${report_prefix}.perf-script.err" |
		sed -n "1,400000p" > "${report_prefix}.perf-script.txt" || true
	perf script -i "$perf_data" --no-inline 2> /dev/null |
		python3 /cachetag-host/benchmarks/fold_perf_script.py \
		> "${report_prefix}.perf-folded.txt" || true
	perf script -i "$perf_data" --no-inline \
		2> "${report_prefix}.perf-script-cachetag.err" |
		awk "BEGIN { RS = \"\"; ORS = \"\\n\\n\" } /cachetag_|vmod_cachetag/ { print }" \
		> "${report_prefix}.perf-script-cachetag.txt" || true
	perf script -i "$perf_data" --no-inline \
		2> "${report_prefix}.perf-script-cachetag-locks.err" |
		awk "BEGIN { RS = \"\"; ORS = \"\\n\\n\" } /cachetag_|vmod_cachetag/ && /pthread|futex|mutex/ { print }" \
		> "${report_prefix}.perf-script-cachetag-locks.txt" || true
}

save_symbol_artifacts

vtc_quiet_flag=
if [ "$VTC_QUIET" = 1 ]; then
	vtc_quiet_flag=-q
else
	vtc_quiet_flag=-v
fi
vinyltest_command="$prefix/bin/$engine_test"
if [ -n "$BENCH_VINYL_CPUSET_CPUS" ]; then
	vinyltest_command="taskset -c $BENCH_VINYL_CPUSET_CPUS $vinyltest_command"
fi

matched_workloads=0
for workload in /results/workloads/*.vtc; do
	name=$(basename "$workload" .vtc)
	if [ -n "$BENCH_WORKLOAD_FILTER" ] &&
	    [ "$name" != "$BENCH_WORKLOAD_FILTER" ]; then
		continue
	fi
	matched_workloads=$((matched_workloads + 1))
	case "$name" in
		noindex_load)
			artifact_prefix=noindex_load
			;;
		*_purge)
			artifact_prefix=${name%_purge}
			;;
		*)
			artifact_prefix=$name
			;;
	esac
	for run in $(seq 1 "$RUNS"); do
		out="/results/${name}.run-${run}.log"
		timing="/results/${name}.run-${run}.time"
		rm -rf /results/phase-markers
		mkdir -p /results/phase-markers
		printf "benchmark %s run %s/%s\n" "$name" "$run" "$RUNS" | tee -a /results/summary.txt
		if perf_record_enabled && should_perf_record_run; then
			if ! command -v perf >/dev/null 2>&1; then
				if [ "$BENCH_PERF_RECORD" = required ]; then
					echo "perf record requested but perf is unavailable" >&2
					exit 1
				fi
				printf "WARNING: perf record requested but perf is unavailable for %s run %s\n" \
					"$name" "$run" | tee -a /results/summary.txt
				python3 /cachetag-host/benchmarks/run_with_metrics.py \
					--metrics "$timing" --phase-marker-dir /results/phase-markers \
					--phase-marker-prefix "$name" --perf "$PERF_MODE" -- \
					$vinyltest_command -t "$VTC_TIMEOUT" \
					-b "$VTC_LOG_BYTES" $vtc_quiet_flag "$workload" > "$out" 2>&1
			else
				perf_data="/results/${name}.run-${run}.perf.data"
				report_prefix="/results/${name}.run-${run}"
				case "$BENCH_PERF_RECORD_SCOPE" in
					system)
						perf_scope=-a
						;;
					command)
						perf_scope=
						;;
					*)
						echo "unknown BENCH_PERF_RECORD_SCOPE=$BENCH_PERF_RECORD_SCOPE" >&2
						exit 1
						;;
				esac
				printf "perf-record %s run %s phase=%s scope=%s target=%s call_graph=%s freq=%s\n" \
					"$name" "$run" "$BENCH_PERF_RECORD_PHASE" \
					"$BENCH_PERF_RECORD_SCOPE" "$BENCH_PERF_RECORD_TARGET" \
					"$BENCH_PERF_RECORD_CALL_GRAPH" \
					"$BENCH_PERF_FREQ" |
					tee -a /results/summary.txt
				case "$BENCH_PERF_RECORD_CALL_GRAPH" in
					fp|dwarf) ;;
					*)
						echo "unknown BENCH_PERF_RECORD_CALL_GRAPH=$BENCH_PERF_RECORD_CALL_GRAPH" >&2
						exit 1
						;;
				esac
				case "$BENCH_PERF_RECORD_PHASE" in
					command)
						python3 /cachetag-host/benchmarks/run_with_metrics.py \
							--metrics "$timing" --phase-marker-dir /results/phase-markers \
							--phase-marker-prefix "$name" --perf "$PERF_MODE" -- \
							perf record -F "$BENCH_PERF_FREQ" \
								--call-graph "$BENCH_PERF_RECORD_CALL_GRAPH" $perf_scope \
							-o "$perf_data" -- \
							$vinyltest_command -t "$VTC_TIMEOUT" \
							-b "$VTC_LOG_BYTES" $vtc_quiet_flag "$workload" > "$out" 2>&1
						;;
					load|warm|concurrent|warm_sweep_clients_*)
						python3 /cachetag-host/benchmarks/run_with_metrics.py \
							--metrics "$timing" --phase-marker-dir /results/phase-markers \
							--phase-marker-prefix "$name" --perf "$PERF_MODE" -- \
							python3 /cachetag-host/benchmarks/run_with_phase_perf.py \
							--perf-data "$perf_data" \
							--marker-dir /results/phase-markers \
							--marker-prefix "$name" \
							--phase "$BENCH_PERF_RECORD_PHASE" \
							--freq "$BENCH_PERF_FREQ" \
							--call-graph "$BENCH_PERF_RECORD_CALL_GRAPH" \
							--scope "$BENCH_PERF_RECORD_SCOPE" \
							--target "$BENCH_PERF_RECORD_TARGET" -- \
							$vinyltest_command -t "$VTC_TIMEOUT" \
							-b "$VTC_LOG_BYTES" $vtc_quiet_flag "$workload" > "$out" 2>&1
						;;
					*)
						echo "unknown BENCH_PERF_RECORD_PHASE=$BENCH_PERF_RECORD_PHASE" >&2
						exit 1
						;;
				esac
				# Keep the marker diagnostic visible beside the workload log.
				if grep -q "phase perf marker not observed" "$out"; then
					printf "perf-record %s run %s produced no profile: phase marker not observed\n" \
						"$name" "$run" | tee -a /results/summary.txt
					if [ "$BENCH_PERF_RECORD" = required ]; then
						exit 1
					fi
				fi
				if [ "$BENCH_PERF_RECORD" = required ] && [ ! -s "$perf_data" ]; then
					echo "required perf record produced no usable artifact for $name run $run" >&2
					exit 1
				fi
				save_symbol_artifacts
				write_perf_reports "$perf_data" "$report_prefix"
			fi
		elif perf_stat_enabled && should_perf_stat_run; then
			perf_stat_csv="/results/${name}.run-${run}.warm.perf-stat.csv"
			perf_stat_marker="/results/${name}.run-${run}.warm.perf-stat.unavailable"
			rm -f "$perf_stat_csv" "$perf_stat_marker"
			if ! command -v perf >/dev/null 2>&1; then
				if [ "$BENCH_PERF_STAT" = required ] || [ "$PERF_MODE" = required ]; then
					echo "perf stat requested but perf is unavailable" >&2
					exit 1
				fi
				write_perf_stat_unavailable perf_binary_missing "$perf_stat_marker"
				python3 /cachetag-host/benchmarks/run_with_metrics.py \
					--metrics "$timing" --phase-marker-dir /results/phase-markers \
					--phase-marker-prefix "$name" --perf "$PERF_MODE" -- \
					$vinyltest_command -t "$VTC_TIMEOUT" \
					-b "$VTC_LOG_BYTES" $vtc_quiet_flag "$workload" > "$out" 2>&1
			else
				if [ "$BENCHMARK_CONTRACT" = runtime-interning-decision-v1 ]; then
					artifact_prefix="/results/${name}.run-${run}"
					printf "controlled-perf-stat %s run %s phases=load,warm target=cache-main events=%s\n" \
						"$name" "$run" "$BENCH_PERF_STAT_EVENTS" | tee -a /results/summary.txt
					python3 /cachetag-host/benchmarks/run_with_metrics.py \
						--metrics "$timing" --phase-marker-dir /results/phase-markers \
						--phase-marker-prefix "$name" --perf off -- \
						python3 /cachetag-host/benchmarks/run_with_controlled_perf.py \
						--artifact-prefix "$artifact_prefix" \
						--stat-events "$BENCH_PERF_STAT_EVENTS" \
						--control-dir "/results/phase-control-${name}-${run}" -- \
						$vinyltest_command -t "$VTC_TIMEOUT" \
						-b "$VTC_LOG_BYTES" $vtc_quiet_flag "$workload" > "$out" 2>&1
					for phase in load warm; do
						phase_csv="${artifact_prefix}.${phase}.perf-stat.csv"
						perf_stat_counted "$phase_csv" || {
							echo "controlled perf stat counted no requested events for $name run $run phase $phase" >&2
							exit 1
						}
						test -s "${artifact_prefix}.${phase}.target.env" || { echo "missing cache-main target identity" >&2; exit 1; }
						test -s "${artifact_prefix}.${phase}.handshake.env" || { echo "missing controlled profiler handshake" >&2; exit 1; }
					done
				else
					printf "perf-stat %s run %s phase=warm target=vinyld events=%s\n" \
						"$name" "$run" "$BENCH_PERF_STAT_EVENTS" | tee -a /results/summary.txt
					python3 /cachetag-host/benchmarks/run_with_metrics.py \
						--metrics "$timing" --phase-marker-dir /results/phase-markers \
						--phase-marker-prefix "$name" --perf "$PERF_MODE" -- \
						python3 /cachetag-host/benchmarks/run_with_phase_perf.py \
						--mode stat \
						--stat-output "$perf_stat_csv" \
						--stat-events "$BENCH_PERF_STAT_EVENTS" \
						--marker-dir /results/phase-markers \
						--marker-prefix "$name" \
						--phase warm \
						--scope command \
						--target vinyld -- \
						$vinyltest_command -t "$VTC_TIMEOUT" \
						-b "$VTC_LOG_BYTES" $vtc_quiet_flag "$workload" > "$out" 2>&1
					if ! perf_stat_counted "$perf_stat_csv"; then
						if [ "$BENCH_PERF_STAT" = required ]; then
							echo "perf stat counted no requested events for $name run $run" >&2
							exit 1
						fi
						write_perf_stat_unavailable no_counted_events "$perf_stat_marker"
					fi
				fi
			fi
		else
			python3 /cachetag-host/benchmarks/run_with_metrics.py \
				--metrics "$timing" --phase-marker-dir /results/phase-markers \
				--phase-marker-prefix "$name" --perf "$PERF_MODE" -- \
				$vinyltest_command -t "$VTC_TIMEOUT" \
				-b "$VTC_LOG_BYTES" $vtc_quiet_flag "$workload" > "$out" 2>&1
		fi
		if grep -qx "swap_activity=1" "$timing"; then
			printf "WARNING: swap activity detected during %s run %s\n" \
				"$name" "$run" | tee -a /results/summary.txt
			{
				printf "workload=%s\n" "$name"
				printf "run=%s\n" "$run"
				grep -E "^(vmstat_pswpin_delta|vmstat_pswpout_delta|vmstat_pgmajfault_delta|meminfo_swapfree_kb_delta)=" "$timing" || true
			} >> /results/SWAP_DETECTED
		fi
		if [ "$BENCH_STORAGE_KIND" = fellow ]; then
			grep -F "io_uring register_buffers_choice" "$out" >/dev/null || {
				echo "Fellow workload did not report io_uring initialization: $name run $run" >&2
				exit 1
			}
			printf "workload=%s\nrun=%s\nio_uring_initialization=observed\n" "$name" "$run" \
				>> /results/fellow-io-uring.env
		fi
		for artifact in /results/${artifact_prefix}*.driver \
		    /results/${artifact_prefix}*.latency_samples.tsv \
		    /results/${artifact_prefix}*.phase4_requests.tsv \
		    /results/${artifact_prefix}*.phase4_boundaries.tsv \
		    /results/${artifact_prefix}*.phase6_memory \
		    /results/${artifact_prefix}*.phase6_memory.smaps \
		    /results/${artifact_prefix}*.cache-main.identity \
		    /results/${artifact_prefix}*.cache-main.smaps_rollup \
		    /results/${artifact_prefix}*.cache-main.maps \
		    /results/${artifact_prefix}*.cache-main.smaps \
		    /results/${artifact_prefix}*.persistence \
		    /results/${artifact_prefix}*.stats; do
			if [ ! -f "$artifact" ]; then
				continue
			fi
			base=$(basename "$artifact")
			case "$base" in
				*.run-*)
					continue
					;;
			esac
			stem=${base%%.*}
			ext=${base#*.}
			cp "$artifact" "/results/${stem}.run-${run}.${ext}"
		done
	done
done
if [ -n "$BENCH_WORKLOAD_FILTER" ] && [ "$matched_workloads" -eq 0 ]; then
	echo "BENCH_WORKLOAD_FILTER=$BENCH_WORKLOAD_FILTER matched no generated workload" >&2
	exit 1
fi
'

rm -f "$docker_cidfile"
trap - INT TERM HUP EXIT

echo "benchmark results: $results_dir"
