export const action = async ({ request }) => {
  const body = await request.json();
  document.getElementById('x').innerHTML = body.note;
  return new Response();
};
