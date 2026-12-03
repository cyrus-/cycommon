(* Minimal single splice turning [cur] into [next] (common prefix/suffix trim). *)

type 'a t = { start : int; delete_count : int; insert : 'a list }

let compute ?(equal = ( = )) (cur : 'a array) (next : 'a array) : 'a t option =
  let cur_len = Array.length cur and next_len = Array.length next in
  let pref = ref 0 in
  while !pref < cur_len && !pref < next_len && equal cur.(!pref) next.(!pref) do
    incr pref
  done;
  let suff = ref 0 in
  while
    !suff < cur_len - !pref
    && !suff < next_len - !pref
    && equal cur.(cur_len - 1 - !suff) next.(next_len - 1 - !suff)
  do
    incr suff
  done;
  let delete_count = cur_len - !pref - !suff in
  let ins_count = next_len - !pref - !suff in
  if delete_count = 0 && ins_count = 0 then None
  else
    Some
      {
        start = !pref;
        delete_count;
        insert = List.init ins_count (fun i -> next.(!pref + i));
      }

let apply (cur : 'a array) (s : 'a t) : 'a array =
  let before = Array.sub cur 0 s.start in
  let after_start = s.start + s.delete_count in
  let after = Array.sub cur after_start (Array.length cur - after_start) in
  Array.concat [ before; Array.of_list s.insert; after ]
