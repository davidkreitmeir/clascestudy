# clascestudy

A Stata program for **classic (cross-sectional) financial event studies**, with native support for multiple event dates per firm and a full suite of test statistics from the modern event-study literature.

`clascestudy` was written by **David H. Kreitmeir** and was originally developed for **Kreitmeir, Lane and Raschky, _"The Value of Names: Civil Society, Information, and Governing Multinationals"_**, where it produced the traditional event-study results (Figure 4, Figures C.5–C.8, Table C.4). It is released here as a standalone tool.

---

## What it does

Given a panel of stock returns and a list of (firm, event-date) pairs, `clascestudy`:

1. Builds an estimation window and an event window around each event.
2. Fits a market model (or Fama–French-style multi-factor model) on the estimation window for **each firm–event combination separately**.
3. Computes daily abnormal returns (ARs) and cumulative abnormal returns (CARs) across the event window.
4. Reports CARs together with four test statistics:

   | Statistic   | Reference                                                                                                        |
   | ----------- | ---------------------------------------------------------------------------------------------------------------- |
   | Simple _t_  | MacKinlay (1997)                                                                                                 |
   | BMP         | Boehmer, Musumeci, and Poulsen (1991)                                                                            |
   | adj. BMP    | Kolari and Pynnönen (2010) — corrects BMP for cross-sectional correlation                                        |
   | GRANK       | Kolari and Pynnönen (2011) — generalised rank test                                                               |

5. Optionally writes the CAR table to an Excel file.

The program is designed so that a firm appearing in two different events is treated as two independent firm–event "panels" — each gets its own estimation window, its own market-model fit, and its own row in the CAR table. The data-prep workflow shown in [`examples/`](examples/) follows the Princeton DSS [Event Study with Stata](https://libguides.princeton.edu/eventstudy) guide for setting this up.

---

## Installation

Drop the `.ado` file somewhere Stata can find it, or just `do` it at the start of your session:

```stata
do "path/to/clascestudy.ado"
```

For a more permanent install, copy **both** `clascestudy.ado` and `clascestudy.sthlp` onto your personal ado path. You can find it by running `sysdir` and looking at `PERSONAL` — drop the files in a `c/` (or `c\` on Windows) subdirectory there, e.g. `PERSONAL/c/clascestudy.ado`. Once installed, `help clascestudy` opens the documentation natively in Stata.

### Dependencies

| Package    | Source                  | Notes                                   |
| ---------- | ----------------------- | --------------------------------------- |
| `rowranks` | SSC (`ssc install rowranks`) | Used inside the GRANK calculation. |

Stata 15 or later. No platform-specific code.

---

## Syntax

```stata
clascestudy varlist , idvar(varname) datevar(varname) evdatevar(varname)
                      returnvar(varname) marketindex(varname)
                      estlbound(#) estubound(#)
                      evlbound(#)  evubound(#)
                      esttradedays(#) evtradedays(#)
                    [ fffactors(varlist) outputfile(string) noadjbmp ]
```

A leading `*` for `varlist` is fine; the program ignores it and only looks at the named options.

### Required options

| Option           | Description                                                                                                                                               |
| ---------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `idvar()`        | Numeric variable that uniquely identifies each **firm–event** panel. (See [Building the input data](#building-the-input-data).)                          |
| `datevar()`      | The trading date for each return observation. Must have a Stata `%t*` date format.                                                                        |
| `evdatevar()`    | The event date attached to this firm-event panel. Must also have a Stata date format. It should be **constant within each `idvar`**.                      |
| `returnvar()`    | The numeric daily return variable.                                                                                                                        |
| `marketindex()`  | A single numeric market-return variable to use in the market model.                                                                                       |
| `estlbound()`    | Positive integer. Estimation window starts `estlbound` trading days **before** the event (i.e. day `−estlbound`).                                         |
| `estubound()`    | Positive integer. Estimation window ends `estubound` trading days **before** the event (i.e. day `−estubound`). Must be smaller than `estlbound`.         |
| `evlbound()`     | Integer. Lower bound of event window relative to the event day (negative = before event, 0 = event day, positive = after event).                          |
| `evubound()`     | Integer. Upper bound of event window. Must be `>= evlbound`.                                                                                              |
| `esttradedays()` | Minimum number of valid trading days a firm-event must have inside the estimation window to be kept.                                                      |
| `evtradedays()`  | Minimum number of valid trading days inside the event window to be kept.                                                                                  |

### Optional

| Option         | Description                                                                                                                                       |
| -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| `fffactors()`  | Additional numeric factors (e.g. `smb hml wml`) to add to the market model — turns it into a Fama–French / Carhart-style multi-factor model.       |
| `outputfile()` | Path to an `.xlsx` file. The CAR table is written to a sheet named `CAR`.                                                                          |
| `noadjbmp`     | Suppress the adjusted-BMP / Kolari–Pynnönen correction. Useful when the cross-correlation calculation is unstable (e.g. very small placebo samples) **or** prohibitively slow (the pairwise correlation matrix is O(N²) in the number of firm-events). |

### Return values

- `r(CARS)` — a matrix with one row per cumulative window. Columns are:

  ```
  From   To   Mean   SD   tTest   BMP   adjBMP   GRANK   N
  ```

  `From` and `To` are event-time bounds in trading days, `Mean` is the average CAR across firm-events, `N` is the number of firm-events that contributed, and the four `pval` columns are two-sided p-values.

---

## Quick example

```stata
* Load the firm-event panel (see examples/ for how to build this).
use clascestudy_input.dta, clear
do clascestudy.ado

clascestudy *, idvar(id) returnvar(ret) ///
    datevar(date) evdatevar(event_date) ///
    estlbound(280) estubound(30) ///
    evlbound(0)    evubound(10)  ///
    esttradedays(200) evtradedays(8) ///
    marketindex(rm) ///
    outputfile("cars.xlsx")
```

Multi-factor (Carhart 4-factor) version — just add the extra factors:

```stata
clascestudy *, idvar(id) returnvar(ret) ///
    datevar(date) evdatevar(event_date) ///
    estlbound(280) estubound(30) evlbound(0) evubound(10) ///
    esttradedays(200) evtradedays(8) ///
    marketindex(rm) fffactors(smb hml wml) ///
    outputfile("cars_ff4.xlsx")
```

Pre-event window (test for anticipation / information leakage):

```stata
clascestudy *, idvar(id) returnvar(ret) ///
    datevar(date) evdatevar(event_date) ///
    estlbound(280) estubound(30) evlbound(-10) evubound(-1) ///
    esttradedays(200) evtradedays(8) ///
    marketindex(rm)
```

When both `evlbound` and `evubound` are negative, the program aggregates the CAR **backwards** from the upper bound — so you see CARs for `[−10, −1]`, `[−9, −1]`, `[−8, −1]`, etc.

---

## Building the input data

Each row of the input dataset belongs to exactly one **firm-event** panel. The variable passed to `idvar()` must take a unique value for each (firm, event) combination. If a single firm has three event dates, that firm contributes **three** independent panels to the input.

The [`examples/`](examples/) folder walks through this end-to-end on simulated data, following the [Princeton DSS Event Study guide](https://libguides.princeton.edu/eventstudy):

```
examples/
├── 00_run_tutorial.do      <- runs everything
├── 01_simulate_data.do     <- creates two raw inputs:
│                              data/stockdata.dta   (firm-date returns)
│                              data/eventdates.dta  (firm-event_date list)
├── 02_prepare_data.do      <- builds data/clascestudy_input.dta
└── 03_run_eventstudy.do    <- calls clascestudy three times
```

### What `02_prepare_data.do` actually does

The Princeton recipe in five moves:

1. **Count events per firm**: collapse the event-date list so each firm has a single row with `eventcount = N events`.
2. **Expand the return panel**: merge the count onto `stockdata.dta` and `expand eventcount`. A firm with three events now has its full return panel replicated three times.
3. **Tag each replica with a "set" number**: within each (firm, date) cell, number the replicas 1, 2, 3, ….
4. **Attach event dates to sets**: number the event dates within each firm the same way, then merge `m:1` on `(firm, set)`. Now every observation knows which event date it belongs to.
5. **Build a unique firm-event id**: `egen id = group(company_id set)`.

That `id` is what you hand to `clascestudy` in `idvar()`. Calendar date stays in `datevar()`; the firm-event's event date stays in `evdatevar()`.

After step 5 the dataset looks like this:

| id | company_id | set | event_date | date       | ret   | rm |
| -- | ---------- | --- | ---------- | ---------- | ----- | ------------- |
| 1  | 1001       | 1   | 2019-04-12 | 2018-01-02 |  0.3  | -0.1          |
| 1  | 1001       | 1   | 2019-04-12 | 2018-01-03 | -0.1  |  0.2          |
| 1  | 1001       | 1   | 2019-04-12 | …          | …     | …             |
| 2  | 1001       | 2   | 2021-07-08 | 2018-01-02 |  0.3  | -0.1          |
| 2  | 1001       | 2   | 2021-07-08 | 2018-01-03 | -0.1  |  0.2          |
| …  | …          | …   | …          | …          | …     | …             |

Note that the return rows for firm 1001 are duplicated across `id=1` and `id=2` — that is the point. Each replica gets its own market-model fit anchored on its own event date.

---

## Running the tutorial

From the repo root:

```bash
cd examples
stata -b do 00_run_tutorial.do
```

or interactively:

```stata
cd "path/to/clascestudy/examples"
do 00_run_tutorial.do
```

You'll get:

- `examples/data/stockdata.dta`, `examples/data/eventdates.dta` — raw simulated inputs
- `examples/data/clascestudy_input.dta` — the firm-event panel
- `examples/output/cars_baseline.xlsx`, `cars_preevent.xlsx`, `cars_strict.xlsx` — CAR tables

The simulation injects a real negative shock around each event, so the baseline run should produce **negative CARs that get more significant as the event window widens**, the pre-event run should produce **noise centred on zero**, and the strict run should look similar to the baseline on a slightly smaller sample.

---

## Notes and caveats

- `clascestudy` uses `preserve`/`restore`, so it doesn't modify your dataset in memory.
- **Variable-slot use.** The GRANK calculation builds ~4 × (estimation-window length) × (event-window length) intermediate variables, which for typical windows exceeds Stata's default `maxvar` of 5,000. `clascestudy` checks at the start of each call and, if `c(maxvar)` is too low, exits with the exact `set maxvar` command you need to run before loading data. As a rule of thumb, `set maxvar 16000` is plenty for typical windows (e.g. 250 estimation × 11 event days). Reference ceilings: BE 2,048; IC and SE 32,767; MP 120,000.
- The program assumes **trading-day** event time, not calendar days. Make sure your input panel contains only trading days (i.e., no weekends/holidays) before you pass it in — otherwise event-time offsets will not line up correctly across firms. The simulation script in `examples/` does this for you.
- If `noadjbmp` is **not** specified, the program computes the average pairwise correlation of estimation-window ARs to build the Kolari–Pynnönen correction. With very few firm-events this correlation can be unstable; in that case use `noadjbmp` and rely on the simple BMP or GRANK p-values.
- The Excel writer expects the parent directory of `outputfile()` to exist. Create it first with `cap mkdir` if needed.

---

## References

- Boehmer, E., Musumeci, J., and Poulsen, A. B. (1991). "Event-study methodology under conditions of event-induced variance." _Journal of Financial Economics_, 30(2), 253–272.
- Kolari, J. W., and Pynnönen, S. (2010). "Event Study Testing with Cross-sectional Correlation of Abnormal Returns." _Review of Financial Studies_, 23(11), 3996–4025.
- Kolari, J. W., and Pynnönen, S. (2011). "Nonparametric rank tests for event studies." _Journal of Empirical Finance_, 18(5), 953–971.
- MacKinlay, A. C. (1997). "Event studies in economics and finance." _Journal of Economic Literature_, 35(1), 13–39.

---

## Citation

The program itself was written by **David H. Kreitmeir**. If you use `clascestudy` in published work, please cite both the software and the paper it was developed for:

> Kreitmeir, D. H. (2026). _clascestudy: Classic financial event study in Stata with support for multiple event dates per firm._ Stata package.
>
> Kreitmeir, D. H., Lane, N., and Raschky, P. A. _The Value of Names: Civil Society, Information, and Governing Multinationals_.

BibTeX entries for both are in [`CITATION.bib`](CITATION.bib).

---

## License

MIT — see [`LICENSE`](LICENSE).
