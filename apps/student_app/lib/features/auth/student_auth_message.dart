String studentAuthMessage(Object error) {
  if (error is StateError) {
    return error.message.toString();
  }
  return 'We could not complete this request. Please try again.';
}
