defmodule Wotex.Runtime.Selection do
  @moduledoc """
  The Form and protocol that were chosen for an operation.

  `Wotex.Runtime.FormSelector` makes this. It also has the security information that is needed to
  get a credential. For the whole Thing, the type is `:thing` and there is no name.

  Being chosen is not permission to send the request.
  """

  alias Wotex.Form
  alias Wotex.Runtime.BindingProfile

  @type t :: %__MODULE__{
          affordance_type: Wotex.Runtime.interaction_type(),
          affordance_name: String.t() | nil,
          affordance: map(),
          operation: atom(),
          form: Form.t(),
          resolved_href: String.t(),
          profile: BindingProfile.t(),
          security: map()
        }

  @enforce_keys [
    :affordance_type,
    :affordance_name,
    :affordance,
    :operation,
    :form,
    :resolved_href,
    :profile,
    :security
  ]
  defstruct @enforce_keys
end
