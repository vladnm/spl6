% List Operations in SWI-Prolog
% Demonstrates common list processing patterns

% List membership - check if element is in list
% Usage: ?- member_check(3, [1,2,3,4]).
member_check(X, [X|_]).
member_check(X, [_|T]) :- member_check(X, T).

% List length - count elements in a list
% Usage: ?- list_length([a,b,c,d], Length).
list_length([], 0).
list_length([_|T], N) :-
    list_length(T, N1),
    N is N1 + 1.

% List concatenation - append two lists
% Usage: ?- list_append([1,2], [3,4], Result).
list_append([], L, L).
list_append([H|T1], L2, [H|T3]) :-
    list_append(T1, L2, T3).

% Reverse a list
% Usage: ?- reverse_list([1,2,3,4], Reversed).
reverse_list(List, Reversed) :-
    reverse_helper(List, [], Reversed).

reverse_helper([], Acc, Acc).
reverse_helper([H|T], Acc, Reversed) :-
    reverse_helper(T, [H|Acc], Reversed).

% Find maximum element in a list
% Usage: ?- find_maximum([3,1,4,1,5,9], Max).
find_maximum([X], X).
find_maximum([H|T], Max) :-
    find_maximum(T, TMax),
    (H > TMax -> Max = H ; Max = TMax).

% Filter even numbers from a list
% Usage: ?- filter_even([1,2,3,4,5,6], Evens).
filter_even([], []).
filter_even([H|T], [H|FilteredT]) :-
    0 =:= H mod 2, !,
    filter_even(T, FilteredT).
filter_even([_|T], FilteredT) :-
    filter_even(T, FilteredT).

% Map operation - square all numbers in a list
% Usage: ?- square_all([1,2,3,4], Squared).
square_all([], []).
square_all([H|T], [SquaredH|SquaredT]) :-
    SquaredH is H * H,
    square_all(T, SquaredT).
