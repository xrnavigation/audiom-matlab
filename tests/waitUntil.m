function happened = waitUntil(condition, seconds)
% waitUntil  Runs callbacks until condition() is true. Says false after so many seconds.
started = tic;
while ~condition() && toc(started) < seconds
    drawnow
    pause(0.01)
end
happened = condition();
end
