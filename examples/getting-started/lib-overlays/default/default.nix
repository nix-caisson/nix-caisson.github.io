{ ... }:
{
  overlay = final: prev: {
    my-project = (prev.my-project or { }) // {
      greeting = name: "Hello, ${name}!";
    };
  };
}
