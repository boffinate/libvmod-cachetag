#!/usr/bin/env python3
"""Cache-process provenance contracts; run in the benchmark Docker image."""

import unittest
from dataclasses import replace
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from run_with_controlled_perf import ProcessIdentity, select_cache_main
from run_with_metrics import ThreadCpuSample, tracked_process_matches
from run_with_phase_perf import target_pids
from decompose_cache_main_smaps import classify_mapping
from summarize_results import (
    cache_main_capture_valid,
    controlled_perf_validity,
    system_memory_artifact_validity,
)


class EngineProcessIdentityTest(unittest.TestCase):
    def test_sampler_requires_cache_main_for_both_engines(self) -> None:
        for engine in ("vinyld", "varnishd"):
            with self.subTest(engine=engine):
                child = ThreadCpuSample(2, 2, 1, "cache-main", f"/prefix/sbin/{engine}", 10, 0, 1, {}, "0")
                self.assertEqual(tracked_process_matches("cache_process", 1, {2: child}), [child])
                manager = replace(child, comm=engine)
                self.assertEqual(tracked_process_matches("cache_process", 1, {2: manager}), [])

    def test_summarizer_preserves_provenance_checks_for_both_engines(self) -> None:
        values = {
            "system_tracked_cache_process_status": "ok",
            "system_tracked_cache_process_comm": "cache-main",
            "system_tracked_cache_process_pid": "2",
            "system_tracked_cache_process_smaps_pss_kb_max": "100",
        }
        for engine in ("vinyld", "varnishd"):
            with self.subTest(engine=engine):
                values["system_tracked_cache_process_exe"] = f"/prefix/sbin/{engine}"
                self.assertEqual(system_memory_artifact_validity(values, 1), (1, "ok"))
                self.assertEqual(system_memory_artifact_validity(values, 0), (0, "sampler_invalid"))
        values["system_tracked_cache_process_exe"] = "/prefix/sbin/unrelated"
        self.assertEqual(system_memory_artifact_validity(values, 1), (0, "cache_process_exe_invalid"))

    def test_controlled_profiler_selects_either_engine_cache_main(self) -> None:
        root = ProcessIdentity(1, 0, "varnishtest", 1, "/prefix/bin/varnishtest")
        for engine in ("vinyld", "varnishd"):
            with self.subTest(engine=engine):
                child = ProcessIdentity(2, 1, "cache-main", 2, f"/prefix/sbin/{engine}")
                with patch("run_with_controlled_perf.process_identities", return_value={1: root, 2: child}):
                    selected, lineage = select_cache_main(1, 0.1)
                self.assertEqual(selected, child)
                self.assertEqual(lineage, [2, 1])

    def test_phase_profiler_vinyld_role_selects_either_engine(self) -> None:
        for engine in ("vinyld", "varnishd"):
            with self.subTest(engine=engine):
                snapshot = ({1: 0, 2: 1}, {1: "varnishtest", 2: "cache-main"}, {1: "", 2: f"/prefix/sbin/{engine}"})
                with patch("run_with_phase_perf.process_snapshot", return_value=snapshot):
                    self.assertEqual(target_pids(1, "vinyld"), [2])

    def test_smaps_decomposition_recognizes_varnish_engine_mappings(self) -> None:
        category, _ = classify_mapping("/prefix/sbin/varnishd", "r-xp", ())
        self.assertEqual(category, "vinyl_cachetag")

    def test_summarizer_accepts_both_engine_provenance_artifacts(self) -> None:
        with TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "metadata.env").write_text("bench_perf_stat_events=instructions\n", encoding="ascii")
            for engine in ("vinyld", "varnishd"):
                with self.subTest(engine=engine):
                    for phase in ("load", "warm"):
                        prefix = root / f"fixture.run-1.{phase}"
                        Path(str(prefix) + ".perf-stat.csv").write_text(
                            "10,,instructions,100.00,\n", encoding="ascii"
                        )
                        Path(str(prefix) + ".handshake.env").write_text(
                            f"handshake_schema=driver-perf-fifo-v1\nphase={phase}\n"
                            "profiler_ready_ack=1\nenable_ack=1\ndisable_ack=1\nphase_complete_ack=1\n",
                            encoding="ascii",
                        )
                        Path(str(prefix) + ".target.env").write_text(
                            f"identity_schema=cache-main-controlled-perf-v1\nphase={phase}\n"
                            f"selected_pid=1\nselected_comm=cache-main\nselected_exe=/prefix/sbin/{engine}\n"
                            "selected_start_time_ticks=2\nboot_id=boot\nstart_task_ids=1\nend_task_ids=1\n"
                            "perf_attached_task_ids=1\nstart_task_count=1\nend_task_count=1\n"
                            "identity_stable=1\ntask_coverage_complete=1\ntask_set_changed=0\n",
                            encoding="ascii",
                        )
                    self.assertEqual(controlled_perf_validity(root, "fixture", 1), (1, "ok"))

                    capture = root / "fixture.run-1.post_load.cache-main"
                    Path(str(capture) + ".identity").write_text(
                        "schema=cache-main-memory-v1\nendpoint=post_load\nselected_comm=cache-main\n"
                        "identity_valid=1\nidentity_post_capture_valid=1\nselected_pid=1\n"
                        f"selected_starttime_ticks=2\nselected_exe=/prefix/sbin/{engine}\nboot_id=boot\n",
                        encoding="ascii",
                    )
                    Path(str(capture) + ".smaps_rollup").write_text("Pss: 100 kB\n", encoding="ascii")
                    self.assertEqual(cache_main_capture_valid(root, "fixture", 1, "post_load"), (1, "ok"))


if __name__ == "__main__":
    unittest.main()
