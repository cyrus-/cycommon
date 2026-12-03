(lang dune 3.16)

(name cycommon)

(generate_opam_files true)

(source
 (github cyrus-/cycommon))

(license MIT)

(authors "Cyrus Omar")

(maintainers "Cyrus Omar <cyology@gmail.com>")

(package
 (name cycommon)
 (synopsis
  "Shared OCaml / js_of_ocaml plumbing for local-first Automerge apps (browser + Node)")
 (depends
  (ocaml (>= 5.1))
  (dune (>= 3.16))
  js_of_ocaml
  js_of_ocaml-ppx
  yojson
  (alcotest :with-test)))
