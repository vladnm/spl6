% Shared helpers for process model tests.

%% find_action_in_structured(+Action, +StructuredList)
%  True if Action appears anywhere in StructuredList, traversing
%  exclusive_branch/2 arm lists.
find_action_in_structured(Action, [H|_]) :-
    action_in_element(Action, H),
    !.
find_action_in_structured(Action, [_|T]) :-
    find_action_in_structured(Action, T).

action_in_element(Action, Action) :-
    Action = action(_, _, _, _, _, _, _).
action_in_element(Action, exclusive_branch(_, Arms)) :-
    member(arm(_, ArmActions), Arms),
    find_action_in_structured(Action, ArmActions).
