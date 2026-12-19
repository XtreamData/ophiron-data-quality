import { fireEvent, render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, describe, expect, test } from "vitest";
import { EXPLORER_WIDTH, FolderToggle, Resizer, useClosedFolders, useExplorerWidth } from "./explorer";

afterEach(() => window.localStorage.clear());

function Folders({ project }: { project: number }) {
  const f = useClosedFolders(project);
  return (
    <ul>
      <li>
        <FolderToggle open={f.isOpen("analyses")} onToggle={() => f.toggle("analyses")} depth={0} label="Analyses" count={3} />
      </li>
      {f.isOpen("analyses") && <li>Customers profile</li>}
    </ul>
  );
}

function Width() {
  const [w, setW] = useExplorerWidth();
  return (
    <>
      <Resizer width={w} onWidth={setW} />
      <output data-testid="w">{w}</output>
    </>
  );
}

describe("the Explorer", () => {
  test("a folder opens and closes, and stays as left per project", async () => {
    const { unmount } = render(<Folders project={4} />);
    const folder = screen.getByRole("button", { name: /Analyses/ });
    expect(folder).toHaveAttribute("aria-expanded", "true");
    expect(screen.getByText("Customers profile")).toBeInTheDocument();
    await userEvent.click(folder);
    expect(folder).toHaveAttribute("aria-expanded", "false");
    expect(screen.queryByText("Customers profile")).not.toBeInTheDocument();
    unmount();
    render(<Folders project={4} />);
    expect(screen.queryByText("Customers profile")).not.toBeInTheDocument();
  });

  test("another project has its own folders", () => {
    window.localStorage.setItem("dq.explorer.closed.4", JSON.stringify(["analyses"]));
    render(<Folders project={5} />);
    expect(screen.getByText("Customers profile")).toBeInTheDocument();
  });

  test("its width changes, is kept, bounded, and reset by a double click", () => {
    const { unmount } = render(<Width />);
    const edge = screen.getByRole("separator", { name: "Explorer width" });
    expect(screen.getByTestId("w").textContent).toBe(String(EXPLORER_WIDTH));
    // (jsdom has no pointer events: dragging is checked in a browser; the keys change the width the same way)
    for (let i = 0; i < 5; i++) fireEvent.keyDown(edge, { key: "ArrowRight" });
    expect(screen.getByTestId("w").textContent).toBe("352");
    unmount();
    render(<Width />);
    expect(screen.getByTestId("w").textContent).toBe("352");
    const again = screen.getByRole("separator", { name: "Explorer width" });
    for (let i = 0; i < 20; i++) fireEvent.keyDown(again, { key: "ArrowLeft" });
    expect(screen.getByTestId("w").textContent).toBe("200");
    fireEvent.doubleClick(again);
    expect(screen.getByTestId("w").textContent).toBe(String(EXPLORER_WIDTH));
    expect(window.localStorage.getItem("dq.explorer.width")).toBeNull();
  });
});
