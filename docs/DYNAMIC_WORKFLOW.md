# Dynamic FLAC2D runs

`matlab/run_dynamic_models.m` generalizes the three seismic-run patterns used
in the research projects. It stages one isolated `Models/Dam_<id>` directory
per run, launches FLAC from that directory, waits for the configured completion
save, and leaves the input files and all generated outputs together there.
The runner terminates only the FLAC process it started. It never terminates
all FLAC or command-shell processes on the machine.

## Project layout

```text
project/
  Templates/
    Dam.dat, Dam.prj, flac.ini, supporting *.fis
    Dam_sc025.dat, Dam_sc025.prj, ...  (when using scales)
  Motions/
    IAA.his or GM1.his, GM2.his, ...
  TimeSteps/
    dt1.txt, dt2.txt, ...             (per-run motion mode)
  RVs_fis/
    RVs1.fis, RVs2.fis, ...           (realization mode)
  Pressure/
    pp1.fis, pressure1.fis, pp1.txt, pressure1.txt, ...
  Models/                            (created by the runner)
```

The `.dat` template uses explicit tokens where inputs vary:
`{{RV_FILE}}`, `{{MOTION_FILE}}`, `{{TIME_STEP}}`, `{{PP_COMMAND}}`, and
`{{PRESSURE_COMMAND}}`. The pressure text files supply the complete FLAC
commands replacing the last two tokens. A fixed-motion template may name its
motion file directly; a per-run template must use `{{MOTION_FILE}}`.
Unlike a broad replacement of `dt`, the time-step token changes only the
intended value. Review the generated `.dat` in `DryRun` mode before launching.

The examples in `examples/` demonstrate the Task 2 fixed-IAA, Task 3
per-record-motion, and Task 4 three-scale patterns. They contain placeholder
paths and set `DryRun=true`; replace those values and set `DryRun=false` only
after checking the staged inputs. The Task 4 ranges mirror the original
three scale scripts; adjust them to the actual local sample set. The Task 2
example deliberately starts with a configurable range instead of the
original partial restart index.

`examples/synthetic/synthetic_short.his` is an eight-point artificial input
that illustrates the history-file layout. It is for staging checks only and
must not be treated as a research acceleration record. Run
`tests/test_dynamic_staging.m` in MATLAB to verify all three patterns without
launching FLAC.

The original project data, model geometry, generated histories, and machine
paths are not included in this public runner. Keep them in the project tree
that you supply via `ProjectRoot`. An existing `Models/Dam_<id>` directory is
never replaced unless `OverwriteExistingRunFolders=true` is set explicitly.

## Completion and execution status

The default `DoneFile` is `dynamic.sav`, matching the earthquake section in
`flac_templates/Dam.dat`. The Task 2–4 examples explicitly override this with
the completion saves used by their original project templates. Always match
`DoneFile` to a save written after the intended analysis and output exports.
The bundled template continues with `save fos.sav` after `save dynamic.sav`;
the latter confirms completion of the earthquake section only.

The checkout is a runner framework, not a complete executable model package.
The bundled `Dam.dat` calls additional FISH files that are not distributed:
`Ininv.fis`, `getting_static_outputs.fis`, `filter.fis`, `int.fis`,
`baseline.fis`, `strain_hist.fis`, `reldispx.fis`, `inipp.fis`, and `excpp.fis`.
Supply compatible versions with your project, checking save names and grid
indices against your model. Put supporting files directly in `Templates/`;
the dynamic runner currently copies top-level `.fis`, `.ini`, and `.his` files.
The generic setup example does not supply the missing dependencies.

`test_dynamic_staging` checks input staging only. It neither launches FLAC
nor demonstrates a completed earthquake analysis. An end-to-end run with the
bundled template remains unverified. Before recording a live demonstration,
verify a complete project with a finite `MaxWaitSeconds`, the intended final
save, and the expected dynamic history outputs.
