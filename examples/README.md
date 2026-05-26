# Tutorial

A worked end-to-end example of `clascestudy` using simulated data.

## Running

From this directory, in Stata:

```stata
do 00_run_tutorial.do
```

That will, in order:

1. **`01_simulate_data.do`** — write `data/stockdata.dta` and `data/eventdates.dta`. A small synthetic universe of 50 firms over 2018–2022 with ~25 events. A real negative shock is injected on event days so the analysis has something to recover.

2. **`02_prepare_data.do`** — follow the [Princeton DSS event study recipe](https://libguides.princeton.edu/eventstudy) to combine the two raw files into a single firm-event panel (`data/clascestudy_input.dta`). The trick is to `expand` the return panel by the number of events per firm and attach the correct event date to each replica.

3. **`03_run_eventstudy.do`** — run `clascestudy` three ways (post-event, pre-event, and a stricter trading-day filter) and write CAR tables to `output/`.

## Expected output

After a successful run:

```
examples/
├── data/
│   ├── stockdata.dta
│   ├── eventdates.dta
│   └── clascestudy_input.dta
└── output/
    ├── cars_baseline.xlsx
    ├── cars_preevent.xlsx
    └── cars_strict.xlsx
```

### Sample CAR tables

In the Stata results window, each `clascestudy` call prints the CAR matrix via `matlist`. Below are the actual numbers from a clean run with the deterministic seed in `01_simulate_data.do`. `From` / `To` are event-time bounds in trading days; `Mean` is the average CAR across firm-events (in percent); `SD` is the standard deviation; `tTest`, `BMP`, `adjBMP`, `GRANK` are two-sided p-values; `N` is the number of firm-events that contributed.

> **Note.** The exact decimals below depend on Stata's random-number generator, which changed default between Stata 14 (`kiss32`) and Stata 15+ (`mt64`). Different Stata versions will produce qualitatively identical patterns but slightly different magnitudes. These numbers are from Stata 15+ with the default RNG.

**Baseline post-event window `[0, +10]`** — the injected ~3.5pp day-0 shock plus the day 1–2 drag is recovered cleanly: every cumulative window has a p-value of essentially zero across all four tests.

```
Event Study Results:

     From         To       Mean         SD      tTest        BMP     adjBMP      GRANK     N
-----------------------------------------------------------------------------------------------
        0          0      -3.08       .355          0   4.75e-14   9.48e-10   3.54e-09    25
        0          1      -4.11       .503   2.22e-16   2.22e-16   3.04e-11   4.77e-10    25
        0          2      -4.68       .617   3.33e-14   3.44e-11   7.55e-08   6.16e-08    25
        0          3      -4.34       .714   1.23e-09   4.17e-07   .0000401   6.59e-06    25
        0          4      -5.07       .800   2.32e-10   2.59e-08   6.25e-06   8.94e-07    25
        0          5      -5.09       .879   7.14e-09   2.56e-07   .0000289   5.85e-06    25
        0          6      -5.37       .952   1.65e-08   4.36e-07   .0000413   6.47e-06    25
        0          7      -6.04      1.020   3.05e-09   3.42e-07   .0000351   4.24e-06    25
        0          8      -5.34      1.080   8.40e-07   5.29e-06   .000220    .0000529    25
        0          9      -5.45      1.140   1.96e-06   .0000109   .000357    .0000795    25
        0         10      -5.86      1.200   1.14e-06   9.74e-06   .000332    .0000934    25
```

**Pre-event window `[-10, -1]`** — used for testing whether the market anticipates the event. The simulator injects no anticipation, so all p-values should be unremarkable. Note the asymmetric aggregation: for pre-event windows, CARs are aggregated *backwards* from the upper bound, so each row is `CAR[from, -1]` with `from` moving from −10 (the full ten-day pre-window) up to −1 (the single trading day immediately before the event).

```
Event Study Results:

     From         To       Mean         SD      tTest        BMP     adjBMP      GRANK     N
-----------------------------------------------------------------------------------------------
       -1        -10      -.226      1.140       .843       .568       .643       .297    25
       -1         -9      -.344      1.080       .750       .523       .604       .479    25
       -1         -8      -.610      1.020       .549       .459       .548       .316    25
       -1         -7      -.368       .950       .699       .735       .783       .570    25
       -1         -6      -.069       .878       .938       .940       .951       .850    25
       -1         -5      -.086       .800       .915       .812       .847       .989    25
       -1         -4      -.293       .714       .681       .912       .929       .857    25
       -1         -3      -.106       .618       .864       .886       .907      1.000    25
       -1         -2      -.206       .505       .684       .957       .965       .950    25
       -1         -1      -.542       .359       .131       .247       .347       .328    25
```

**Strict trading-day filter** — same windows as baseline but with `esttradedays(225)` and `evtradedays(11)`. Demonstrates how the program drops thinly-traded firm-events, but on this simulated dataset every firm-event has a full dense panel, so the strict filter drops nobody and the table is bit-identical to baseline. Real-world data with missing observations will see `N` shrink relative to baseline.

## Reproducibility

`01_simulate_data.do` sets `set seed 20260526`, so re-running the tutorial gives identical inputs every time, and `clascestudy` is deterministic on a fixed input — so anyone running the tutorial should obtain the exact numbers shown above.
