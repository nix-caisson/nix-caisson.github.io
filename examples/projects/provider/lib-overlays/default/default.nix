{ ... }:
{
  overlay = final: prev: {
    acme = (prev.acme or { }) // {
      motd = hostName: "Welcome to ${hostName}, managed by acme.";
    };
  };
}
