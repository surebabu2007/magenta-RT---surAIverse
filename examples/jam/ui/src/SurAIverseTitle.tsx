/**
 * Animated brand title for the Jam UI.
 */

interface SurAIverseTitleProps {
  accentColor: string;
}

export function SurAIverseTitle({ accentColor }: SurAIverseTitleProps) {
  return (
    <header className="sur-aiverse-header" aria-label="surAIverse">
      <h1
        className="sur-aiverse-title"
        style={{ '--sur-accent': accentColor } as React.CSSProperties}
      >
        <span className="sur-aiverse-part">sur</span>
        <span className="sur-aiverse-ai">AI</span>
        <span className="sur-aiverse-part">verse</span>
      </h1>
    </header>
  );
}
