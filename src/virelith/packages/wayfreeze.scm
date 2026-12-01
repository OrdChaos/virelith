;;; wayfreeze for Virelith.
;;;
;;; wayfreeze 0.2.1 is built from its upstream release tag.  Its Cargo
;;; dependency closure is generated from the release Cargo.lock and supplied
;;; locally by (virelith packages wayfreeze-crates), so builds need no network.
;;;
;;; wayfreeze takes a screenshot, displays it in a layer-shell surface and
;;; keeps the screen frozen until it is killed (or clicked); screenshot
;;; pipelines can then select a region on the frozen image.  It speaks
;;; wlr-layer-shell and wlr-screencopy, both provided by Niri.

(define-module (virelith packages wayfreeze)
  #:use-module (virelith packages wayfreeze-crates)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages xdisorg)
  #:use-module (gnu packages freedesktop)
  #:use-module (guix build-system cargo)
  #:use-module (guix git-download)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (guix packages)
  #:export (wayfreeze))

(define %wayfreeze-version "0.2.1")
(define %wayfreeze-commit "59ac913ebb71920992c52dc1002535b733994397") ; tag 0.2.1

(define-public wayfreeze
  (package
    (name "wayfreeze")
    (version %wayfreeze-version)
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/Jappie3/wayfreeze")
             (commit %wayfreeze-commit)))
       (file-name (git-file-name name version))
       (sha256
        (base32 "19qv8i9fnqsmq0q8577809ndqrlcx059xgsci83vbifdzpc5yaq8"))))
    (build-system cargo-build-system)
    (arguments
     (list
      #:tests? #f
      #:install-source? #f))
    (native-inputs
     (list pkg-config))
    (inputs
     (cons* libxkbcommon
            wayland
            (wayfreeze-cargo-inputs 'wayfreeze)))
    (home-page "https://github.com/Jappie3/wayfreeze")
    (synopsis "Freeze the screen of a Wayland compositor")
    (description
     "wayfreeze takes a screenshot of every output and displays it in a
layer-shell surface, keeping the screen frozen until the process exits.  It is
meant to be run right before a region-selection screenshot so that the
selection happens on a still image instead of live content.")
    (license license:agpl3)))
