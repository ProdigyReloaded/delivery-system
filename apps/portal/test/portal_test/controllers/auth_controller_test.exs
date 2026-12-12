# Copyright 2026, Phillip Heller
#
# This file is part of Prodigy Reloaded.
#
# Prodigy Reloaded is free software: you can redistribute it and/or modify it under the terms of the GNU Affero General
# Public License as published by the Free Software Foundation, either version 3 of the License, or (at your
# option) any later version.
#
# Prodigy Reloaded is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even
# the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU Affero General Public License for more details.
#
# You should have received a copy of the GNU Affero General Public License along with Prodigy Reloaded. If not,
# see <https://www.gnu.org/licenses/>.

defmodule Prodigy.Portal.AuthControllerTest do
  use Prodigy.Portal.ConnCase, async: true

  alias Prodigy.Portal.Accounts
  alias Prodigy.Portal.Accounts.Scope
  alias Prodigy.Portal.AuthController

  import Prodigy.Portal.AccountsFixtures

  # The Ueberauth plug runs only through the router; calling the action
  # directly with :ueberauth_auth assigned stands in for a completed
  # provider round-trip.
  defp callback(conn, email, uid) do
    auth = %Ueberauth.Auth{provider: :github, uid: uid, info: %Ueberauth.Auth.Info{email: email}}

    conn
    |> Map.replace!(:secret_key_base, Prodigy.Portal.Endpoint.config(:secret_key_base))
    |> init_test_session(%{})
    |> fetch_flash()
    |> assign(:current_scope, Scope.for_user(nil))
    |> assign(:ueberauth_auth, auth)
    |> AuthController.callback(%{})
  end

  describe "GitHub callback" do
    test "a brand-new user is signed in and sent to the signup wizard", %{conn: conn} do
      email = unique_user_email()
      conn = callback(conn, email, "gh-new")

      assert redirected_to(conn) == ~p"/signup"
      assert get_session(conn, :user_token)
      assert Accounts.get_user_by_email(email)
    end

    test "a returning user with a service account is sent home", %{conn: conn} do
      email = unique_user_email()
      _ = callback(conn, email, "gh-back")
      user = Accounts.get_user_by_email(email)

      {:ok, _} =
        Prodigy.Core.Data.Service.Enroller.create_subscriber("AUCB01", "SECRET",
          portal_user_id: user.id
        )

      conn = callback(build_conn(), email, "gh-back")
      assert redirected_to(conn) == ~p"/"
    end
  end
end
