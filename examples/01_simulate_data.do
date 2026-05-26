/******************************************************************************
  01_simulate_data.do

  Generates a small synthetic panel that mimics the structure of a typical
  event study dataset:

    * stockdata.dta  -- daily returns for ~50 firms over 2018-2022, plus a
                       common market return.
    * eventdates.dta -- a list of (firm, event_date) pairs.  Some firms
                       appear more than once so the tutorial demonstrates
                       handling of multiple event dates per firm.

  A *real* negative shock is injected around each event so the event study
  has something to find.  No actual stock prices are used.

******************************************************************************/

clear all
set seed 20260526
set more off

cap mkdir data

* ---------------------------------------------------------------------------
* 1. Build a daily calendar of business days for 2018-2022
* ---------------------------------------------------------------------------
local start = mdy(1, 2, 2018)        // first business day of 2018
local end   = mdy(12, 30, 2022)

set obs `=`end' - `start' + 1'
gen date = `start' + _n - 1
format date %td
gen dow  = dow(date)
keep if inrange(dow, 1, 5)           // Mon-Fri only
drop dow
gen t = _n
tempfile calendar
save `calendar'

local T = _N
di as text "Trading days simulated: `T'"

* ---------------------------------------------------------------------------
* 2. Simulate a common market return series (daily, in percent)
* ---------------------------------------------------------------------------
gen rm = rnormal(0.03, 1.0)   // ~7.5% annual drift, 16% annual vol
tempfile market
save `market'

* ---------------------------------------------------------------------------
* 3. Simulate firm-level returns via a one-factor model
*      r_it = alpha_i + beta_i * r_mt + eps_it
* ---------------------------------------------------------------------------
local Nfirms = 50

clear
set obs `Nfirms'
gen company_id = 1000 + _n           // firm IDs 1001..1050
gen alpha      = rnormal(0, 0.02)    // small idiosyncratic drift
gen beta       = runiform(0.6, 1.4)  // market betas
gen sigma      = runiform(1.0, 2.5)  // idiosyncratic vol (in percent)
tempfile firms
save `firms'

* Cross firms with the calendar
use `calendar', clear
cross using `firms'
merge m:1 date using `market', nogen keep(3)

gen ret = alpha + beta * rm + rnormal(0, sigma)
keep company_id date ret rm
sort company_id date

tempfile stock_clean
save `stock_clean'

* ---------------------------------------------------------------------------
* 4. Pick events and inject a treatment effect
*
*    We pick 25 (firm, date) pairs.  Roughly a quarter of firms get more
*    than one event so the tutorial has to handle the multi-event case.
*    Each event drops the firm's return by ~3.5% on the event day with
*    a smaller drag for a few days after.
* ---------------------------------------------------------------------------
use `stock_clean', clear

* Eligible event window: keep events well inside the sample so the
* estimation window fits.  At least 280 trading days before and 30 after.
gen tnum = _n
bys company_id (date): replace tnum = _n
egen max_t = max(tnum), by(company_id)
gen eligible = tnum >= 320 & tnum <= max_t - 30
drop tnum max_t

* Sample 25 events
preserve
  keep if eligible
  gen u = runiform()
  bys company_id (u): keep if _n == 1   // at most one event per firm initially
  sort u
  keep if _n <= 18
  keep company_id date
  rename date event_date
  tempfile primary
  save `primary'
restore

* Add a few firms that get an additional event so we have multi-event firms
preserve
  keep if eligible
  merge m:1 company_id using `primary', keepusing(company_id) keep(3) nogen
  gen u = runiform()
  bys company_id (u): keep if _n == 1
  sort u
  keep if _n <= 7
  keep company_id date
  rename date event_date
  append using `primary'
  duplicates drop company_id event_date, force
  sort company_id event_date
  save `primary', replace
restore

drop eligible

* ---------------------------------------------------------------------------
* 5. Inject the treatment effect on the event day and the two following days
* ---------------------------------------------------------------------------
preserve
  use `primary', clear
  gen evshock_d0 = -3.5 + rnormal(0, 0.6)   // day 0 hit
  gen evshock_d1 = -1.5 + rnormal(0, 0.5)
  gen evshock_d2 = -0.8 + rnormal(0, 0.5)
  tempfile shocks
  save `shocks'
restore

* Apply the shocks
forvalues d = 0/2 {
  preserve
    use `shocks', clear
    gen date = event_date + `d'
    keep company_id date evshock_d`d'
    tempfile s`d'
    save `s`d''
  restore
  merge 1:1 company_id date using `s`d'', nogen keep(1 3)
  replace ret = ret + evshock_d`d' if !missing(evshock_d`d')
  drop evshock_d`d'
}

* ---------------------------------------------------------------------------
* 6. Save tutorial datasets
* ---------------------------------------------------------------------------
keep company_id date ret rm
sort company_id date
label var company_id   "Firm identifier"
label var date         "Trading date"
label var ret          "Daily return (percent)"
label var rm "Daily market return (percent)"
save "data/stockdata.dta", replace

use `primary', clear
sort company_id event_date
label var company_id "Firm identifier"
label var event_date "Event date"
save "data/eventdates.dta", replace

di as result _n "Wrote data/stockdata.dta and data/eventdates.dta"
use "data/eventdates.dta", clear
di as text _n "Event date sample:"
list company_id event_date in 1/10, sep(0)

use "data/eventdates.dta", clear
bys company_id: gen n_events = _N
bys company_id: keep if _n == 1
tab n_events
