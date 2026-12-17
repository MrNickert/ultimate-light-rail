# Design constraints — Ultimate Light Rail 2.0.0

Station approaches use the tram traffic system. Light Rail Track uses the native railway builder. ULR supplies crossovers and reversing layouts while TF3 handles route planning.

API v1 keeps track and pedestrian geometry under Core control. Classic profiles have two tracks per level. The configurable profile offers one to six tracks on one Surface or Elevated level. Both public APIs serve passengers. The built-in Cargo and Combined stations reuse Core layouts internally.

The underground station uses a fixed native hall; surface and elevated stations support custom 20m components. Elevated stations have a structural deck and central street access. Space for a separately placed bus stop is decoration; the core does not create an integrated functional bus stop.

A dedicated Light Rail menu keeps bundled stations and third-party designs together. The UI uses native replacement mechanisms and internal recipe/tool integration. Compatibility with every other UI mod is not guaranteed.

Updates and extensions preserve the documented API v1 contract. A feature that requires a breaking contract change belongs in a new API version alongside v1, rather than changing the meaning of existing v1 designs. See the [compatibility policy](compatibility.md).
