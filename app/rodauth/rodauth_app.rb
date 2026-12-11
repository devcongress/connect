class RodauthApp < Rodauth::Rails::App
  # auth configuration
  configure ::AdminRodauthPlugin, :admin
  configure ::UserRodauthPlugin, :user

  route do |r|
    # this block is running inside of a roda route
    # see https://github.com/jeremyevans/roda#usage-

    # auth route configuration
    r.rodauth(:admin)
    r.rodauth(:user)

    # Restore only the account for the portal being visited.
    case r.path.split("/", 3)[1]
    when "admin", "manage"
      rodauth(:admin).load_memory
    when "dashboard", "company", "developer"
      rodauth(:user).load_memory
    end

    # ==> Authenticating requests
    # Call `rodauth.require_account` for requests that you want to
    # require authentication for. For example:
    #
    # # authenticate /dashboard/* and /account/* requests
    # if r.path.start_with?("/dashboard") || r.path.start_with?("/account")
    #   rodauth.require_account
    # end
  end
end
