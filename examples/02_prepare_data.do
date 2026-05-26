/******************************************************************************
  02_prepare_data.do

  Builds the event-company panel that `clascestudy` expects, following the
  Princeton DSS libguide approach:

    https://libguides.princeton.edu/eventstudy

  Logic:
    * Each firm can have multiple event dates.
    * We duplicate the firm's full return panel once per event date.
    * Each (firm x event) replica gets a unique numeric `id`.
    * Every observation within a replica carries the same `event_date`.

  The resulting dataset has the variables `clascestudy` needs:

      id            - unique firm-event identifier (numeric)
      date          - trading date
      event_date    - the event date attached to this firm-event panel
      ret           - the firm's daily return
      rm - the daily market return

  Output: data/clascestudy_input.dta
******************************************************************************/

clear all
set more off

* ---------------------------------------------------------------------------
* Step 1: count event dates per firm
* ---------------------------------------------------------------------------
use "data/eventdates.dta", clear
sort company_id event_date
by company_id: gen eventcount = _N

* Collapse to one row per firm with its event count
by company_id: keep if _n == 1
keep company_id eventcount
sort company_id
tempfile eventcount
save `eventcount'

* ---------------------------------------------------------------------------
* Step 2: merge counts onto the stock panel and expand
* ---------------------------------------------------------------------------
use "data/stockdata.dta", clear
sort company_id
merge m:1 company_id using `eventcount'
tab _merge
keep if _merge == 3
drop _merge

* Duplicate each firm's panel once for every event date it has.
expand eventcount
drop eventcount

* Within each firm, label every observation with the "set" number it
* belongs to.  All rows for the first event get set==1, all rows for
* the second event get set==2, etc.
sort company_id date
by company_id date: gen set = _n
sort company_id set date

tempfile stockdata_expanded
save `stockdata_expanded'

* ---------------------------------------------------------------------------
* Step 3: attach each event date to its matching set of stock rows
* ---------------------------------------------------------------------------
use "data/eventdates.dta", clear
sort company_id event_date
by company_id: gen set = _n
sort company_id set
tempfile eventdates_set
save `eventdates_set'

use `stockdata_expanded', clear
merge m:1 company_id set using `eventdates_set'
tab _merge

* Drop firm-set replicas that have no matching event row (shouldn't
* happen by construction here, but the libguide recommends checking).
list company_id if _merge == 2
keep if _merge == 3
drop _merge

* ---------------------------------------------------------------------------
* Step 4: build the unique firm-event id that `clascestudy` will use
* ---------------------------------------------------------------------------
egen id = group(company_id set)
label var id "Unique firm-event identifier"

* `clascestudy` reads the event date and the trading date from `evdatevar`
* and `datevar`.  Make sure both are in Stata date format.
format date       %td
format event_date %td

* Some sanity-check output
di _n "Firm-event panels constructed: " 
qui levelsof id, local(ids)
local n_ids : word count `ids'
di "  id count = `n_ids'"

qui count if date == event_date
di "  rows where date == event_date = " r(N) "  (should equal id count)"

order id company_id set event_date date ret rm
sort id date

* ---------------------------------------------------------------------------
* Step 5: save the dataset that feeds into clascestudy
* ---------------------------------------------------------------------------
save "data/clascestudy_input.dta", replace
di as result _n "Wrote data/clascestudy_input.dta"
describe
