defmodule Wotex.Runtime.Request do
  @moduledoc """
  A request for a protocol package.

  It has the operation, the Form with its complete address, the ID, the deadline and the input.
  For the whole Thing, the type is `:thing` and there is no name.

  You receive this in a `Wotex.Runtime.Transport`; you do not create it. The credential is not
  in here but in the `Wotex.Runtime.ExecutionContext`, so a request can be logged if its input
  can.
  """

  alias Wotex.Form
  alias Wotex.Runtime.{BindingProfile, Context, Selection}

  @type t :: %__MODULE__{
          operation: atom(),
          affordance_type: Wotex.Runtime.interaction_type(),
          affordance_name: String.t() | nil,
          form: Form.t(),
          resolved_href: String.t(),
          profile: BindingProfile.t(),
          request_id: String.t(),
          deadline: Context.deadline(),
          input: term()
        }

  @enforce_keys [
    :operation,
    :affordance_type,
    :affordance_name,
    :form,
    :resolved_href,
    :profile,
    :request_id,
    :deadline,
    :input
  ]
  defstruct @enforce_keys

  @doc """
  Builds the credential-free request for a selected Form.

  The request copies the operation, affordance, Form, resolved href and
  binding profile from `selection`, takes the request identity and deadline
  from `context`, and carries `input` unchanged. Runtime calls it before every
  transport exchange; a `Wotex.Runtime.Transport` implementation and its tests
  use it to build the same request a consumer operation would send. No
  credential is ever part of the value.
  """
  @spec from_selection(Selection.t(), Context.t(), term()) :: t()
  def from_selection(%Selection{} = selection, %Context{} = context, input) do
    %__MODULE__{
      operation: selection.operation,
      affordance_type: selection.affordance_type,
      affordance_name: selection.affordance_name,
      form: selection.form,
      resolved_href: selection.resolved_href,
      profile: selection.profile,
      request_id: Context.request_id(context),
      deadline: Context.deadline(context),
      input: input
    }
  end
end
