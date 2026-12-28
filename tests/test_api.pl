% test_api.pl — the semantic contract (src/api.pl)
%
% Every status is reachable and explicit; every answer carries the contract, engine and
% knowledge versions; the closed-world reading is stated; the two transports agree;
% the answers match the engine's own predicates.
% Standalone:
%   swipl -q -g "consult('tests/test_api'),(run_api_tests->halt(0);halt(1))" -t "halt(1)"

:- module(test_api, [run_api_tests/0]).
:- use_module('../src/sempl_paths').

:- use_module(library(plunit), [run_tests/1]).
:- use_module(library(lists)).
:- use_module(library(http/json)).
:- use_module(library(http/http_client)).
:- use_module(library(http/http_json)).
:- use_module(library(http/thread_httpd)).
:- use_module(sempl(api)).
:- use_module(sempl(custody_query), [why_not/4]).

req(Op, Params, Resp) :- api_request(_{op: Op, params: Params}, Resp).

run_api_tests :- run_tests(api).

:- begin_tests(api).

test(every_response_is_versioned) :-
    req("version", _{}, R),
    R.status == ok, R.contract == '0.1',
    string(R.engine), string(R.knowledge), string_length(R.knowledge, 12),
    R.result.knowledge == R.knowledge.

test(processes_lists_the_library) :-
    req("processes", _{}, R), R.status == ok,
    memberchk("expense_reimbursement", R.result.processes),
    memberchk("engine_maintenance", R.result.processes).

test(explain_step_agrees_with_the_engine) :-
    req("explain_step", _{process: "expense_reimbursement", step: "ex4", executed: ["ex1"]}, R),
    R.status == ok, R.result.state == "blocked", R.result.reading == "closed_world",
    R.result.blockers = [B], B.missing == "expense_claim", B.suppliers == ["ex3"],
    why_not(domain(expense_reimbursement), [ex1], ex4, blocked([_])).

test(explain_step_defaults_executed_to_the_steps_before) :-
    req("explain_step", _{process: "expense_reimbursement", step: "ex4"}, R),
    R.result.state == "ready", R.result.executed == ["ex1", "ex2", "ex3"].

test(determinacy_reports_models_and_contradiction) :-
    req("determinacy", _{process: "engine_maintenance"}, R),
    R.status == ok, R.result.models == 1, R.result.open_pairs == 0,
    R.result.contradictory == false.

test(not_found_is_explicit) :-
    req("determinacy", _{process: "no_such_process"}, R1), R1.status == not_found,
    req("explain_step", _{process: "sales", step: "zz9"}, R2), R2.status == not_found.

test(invalid_requests_are_explicit) :-
    req("explain_step", _{process: "sales"}, R1), R1.status == invalid_request,
    req("fly", _{}, R2), R2.status == invalid_request,
    api_request(_{params: _{}}, R3), R3.status == invalid_request,
    req("explain_step", _{process: "sales", step: "sr1", executed: "sr0"}, R4),
    R4.status == invalid_request,
    api_json("not json", T), atom_json_dict(T, D, []), D.status == "invalid_request".

test(a_deadline_gives_timeout_not_failure) :-
    api_request(_{op: "determinacy", params: _{process: "incident_management"}, deadline_ms: 20}, R),
    R.status == timeout, R.result == null.

test(the_caller_id_is_echoed) :-
    api_request(_{op: "version", id: "abc-1"}, R), R.id == "abc-1".

test(the_json_transport_matches_the_dict_interface) :-
    api_json("{\"op\":\"determinacy\",\"params\":{\"process\":\"engine_maintenance\"}}", T),
    atom_json_dict(T, D, []),
    req("determinacy", _{process: "engine_maintenance"}, R),
    D.result.models == R.result.models, D.status == "ok".

test(the_http_transport_round_trips) :-
    Port = 18765,
    api_serve_http(Port),
    format(atom(URL), 'http://localhost:~w/api', [Port]),
    call_cleanup(
        http_post(URL, json(_{op: "explain_step",
                             params: _{process: "expense_reimbursement", step: "ex4"}}),
                  Reply, [json_object(dict)]),
        http_stop_server(Port, [])),
    Reply.status == "ok", Reply.result.state == "ready".

:- end_tests(api).
