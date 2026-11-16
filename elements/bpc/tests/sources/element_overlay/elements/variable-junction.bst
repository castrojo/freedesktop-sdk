kind: junction
sources:
- kind: local
  path: subproject
- kind: element_overlay
  element: elements/hello.bst
  overlay: files/overrides/hello.yml
