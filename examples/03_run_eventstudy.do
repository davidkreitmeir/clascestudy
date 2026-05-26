/******************************************************************************
  03_run_eventstudy.do

  Runs the classic event study on the simulated firm-event panel built by
  02_prepare_data.do.

  Three example specifications:

    (A) Baseline post-event window [0, 10]   - the "main" event study
    (B) Pre-event window         [-10, -1]  - tests for pre-trends
    (C) Tighter trading-day filter           - robustness

  Each call writes its CAR table to output/.
******************************************************************************/

clear all
set more off

* clascestudy needs maxvar headroom for the GRANK intermediate variables.
* For these example windows (250 estimation days, up to 11 event days) the
* program reports a required value of 15,750 -- we round up to 16,000.
* This MUST be set before any `use` of the panel.
set maxvar 16000

cap mkdir output

* Load the firm-event panel produced by the prep step
use "data/clascestudy_input.dta", clear

* Load the clascestudy program (assumes you run this do-file from the
* repo root so that the .ado is one directory up)
do "../clascestudy.ado"

* ---------------------------------------------------------------------------
* (A) Baseline:  [0, 10] event window, [-280, -30] estimation window
* ---------------------------------------------------------------------------
clascestudy *, idvar(id) returnvar(ret) datevar(date) evdatevar(event_date) ///
    estlbound(280) estubound(30) ///
    evlbound(0)    evubound(10)  ///
    esttradedays(200) evtradedays(8) ///
    marketindex(rm) ///
    outputfile("output/cars_baseline.xlsx")

* ---------------------------------------------------------------------------
* (B) Pre-event window:  [-10, -1]
*     Useful for checking whether the market anticipates the event
* ---------------------------------------------------------------------------
use "data/clascestudy_input.dta", clear

clascestudy *, idvar(id) returnvar(ret) datevar(date) evdatevar(event_date) ///
    estlbound(280) estubound(30) ///
    evlbound(-10)  evubound(-1)  ///
    esttradedays(200) evtradedays(8) ///
    marketindex(rm) ///
    outputfile("output/cars_preevent.xlsx")

* ---------------------------------------------------------------------------
* (C) Stricter trading-day requirement
* ---------------------------------------------------------------------------
use "data/clascestudy_input.dta", clear

clascestudy *, idvar(id) returnvar(ret) datevar(date) evdatevar(event_date) ///
    estlbound(280) estubound(30) ///
    evlbound(0)    evubound(10)  ///
    esttradedays(225) evtradedays(11) ///
    marketindex(rm) ///
    outputfile("output/cars_strict.xlsx")

di as result _n "Done.  See output/ for the three CAR tables."
